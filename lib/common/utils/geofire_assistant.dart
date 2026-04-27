import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart'; // For compute()
import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';
import 'package:swiftrun/common/utils/utils.dart';
import 'package:swiftrun/core/controller/session_controller.dart';
import 'package:swiftrun/core/model/driver_model.dart';
import 'package:swiftrun/features/booking/model/nearby_driver_model.dart';
import 'package:swiftrun/global/global.dart';

class GeoFireAssistant {
  static List<CloseByDriverModel> nearestDrivers = [];
  static late Stream<List<DocumentSnapshot>> stream;
  static late StreamSubscription<DocumentSnapshot>? tripStreamSubscription;

  static String _resolveCurrentUserId() {
    final firebaseUid = firebaseAuth.currentUser?.uid;
    if (firebaseUid != null && firebaseUid.isNotEmpty) {
      return firebaseUid;
    }
    try {
      final sessionUid = SessionController.to.userData.userID;
      if (sessionUid != null && sessionUid.isNotEmpty) {
        return sessionUid;
      }
    } catch (_) {
      // SessionController may not be ready yet; handled by empty return.
    }
    return '';
  }

  static void deleteOfflineDriverFromList(String driverId) {
    int indexNumber =
        nearestDrivers.indexWhere((element) => element.driversId == driverId);
    nearestDrivers.removeAt(indexNumber);
    Logger.i(driverId);
  }

  static void updateCloseByDrivers(CloseByDriverModel closeByDriverModel) {
    int indexNumber = nearestDrivers.indexWhere(
        (element) => element.driversId == closeByDriverModel.driversId);

    nearestDrivers[indexNumber].latitude = closeByDriverModel.latitude;
    nearestDrivers[indexNumber].longitude = closeByDriverModel.longitude;
    log("updateCloseByDrivers");
  }

  static Future<DriverModel?> getDriverDetails(String driverID) async {
    try {
      Logger.i("Fetching driver details for ID: $driverID");
      final docSnapshot =
          await fDataBase.collection("Drivers").doc(driverID).get();
      if (docSnapshot.exists) {
        var data = docSnapshot.data() as Map<String, dynamic>;
        Logger.i("Raw driver data: $data");
        Logger.i("Profile picture URL: ${data['profilePic']}");

        var driverModel = DriverModel.fromJson(data);
        Logger.i("Parsed driver model: firstName=${driverModel.firstName}, picturePath=${driverModel.picturePath}");
        return driverModel;
      } else {
        Logger.error("Driver not found for ID: $driverID");
        return null;
      }
    } catch (e) {
      Logger.error("Error fetching driver details: $e");
      return null;
    }
  }

  static Future<Map<String, List<DocumentSnapshot>>>
      getDeliveriesHistory() async {
    try {
      final userId = _resolveCurrentUserId();
      if (userId.isEmpty) {
        return {};
      }

      final Set<String> seenPaths = <String>{};
      final List<DocumentSnapshot> requestDocs = <DocumentSnapshot>[];
      final List<DocumentSnapshot> scheduledDocs = <DocumentSnapshot>[];

      // Be tolerant to legacy field naming across versions.
      const userFieldCandidates = <String>["userID", "userId", "uid"];

      for (final field in userFieldCandidates) {
        try {
          final requestData = await fDataBase
              .collection("DeliveryRequests")
              .where(field, isEqualTo: userId)
              .get();
          for (final doc in requestData.docs) {
            if (seenPaths.add(doc.reference.path)) {
              requestDocs.add(doc);
            }
          }
        } catch (_) {
          // Ignore candidate failures and continue trying others.
        }
      }

      for (final field in userFieldCandidates) {
        try {
          final scheduledData = await fDataBase
              .collection("ScheduleRequest")
              .where(field, isEqualTo: userId)
              .get();
          for (final doc in scheduledData.docs) {
            if (seenPaths.add(doc.reference.path)) {
              scheduledDocs.add(doc);
            }
          }
        } catch (_) {
          // Ignore candidate failures and continue trying others.
        }
      }

      // Group the documents by status
      Map<String, List<DocumentSnapshot>> groupedData = {};

      // Add instant deliveries
      for (var doc in requestDocs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        String status = (data['status'] ?? '').toString().trim().toLowerCase();
        if (status.isEmpty || status == "waiting") continue;
        if (!groupedData.containsKey(status)) {
          groupedData[status] = [];
        }
        groupedData[status]!.add(doc);
      }

      // Add scheduled deliveries
      for (var doc in scheduledDocs) {
        final data = doc.data() as Map<String, dynamic>? ?? {};
        String status = (data['status'] ?? '').toString().trim().toLowerCase();
        if (status.isEmpty) continue;
        if (!groupedData.containsKey(status)) {
          groupedData[status] = [];
        }
        groupedData[status]!.add(doc);
      }

      // Sort each status bucket by created date descending.
      for (final entry in groupedData.entries) {
        entry.value.sort((a, b) {
          final ad = (a.data() as Map<String, dynamic>? ?? {})['dateCreated'];
          final bd = (b.data() as Map<String, dynamic>? ?? {})['dateCreated'];
          final at = ad is Timestamp ? ad.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
          final bt = bd is Timestamp ? bd.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
          return bt.compareTo(at);
        });
      }

      log("Active $userId");
      Logger.i(groupedData);
      // Return the grouped data
      return groupedData;
    } catch (e, stackTrace) {
      log("Error getting request $e, $stackTrace");
      return {};
    }
  }

  static void onSendCallInvitationFinished(
    String code,
    String message,
    List<String> errorInvitees,
  ) {
    if (errorInvitees.isNotEmpty) {
      var userIDs = '';
      for (var index = 0; index < errorInvitees.length; index++) {
        if (index >= 5) {
          userIDs += '... ';
          break;
        }

        final userID = errorInvitees.elementAt(index);
        userIDs += '$userID ';
      }
      if (userIDs.isNotEmpty) {
        userIDs = userIDs.substring(0, userIDs.length - 1);
      }

      var message = "User doesn't exist or is offline: $userIDs";
      if (code.isNotEmpty) {
        message += ', code: $code, message:$message';
      }
      toastification.show(
        title: Text(message),
        autoCloseDuration: const Duration(milliseconds: 2300),
        alignment: Alignment.topCenter,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        showProgressBar: false,
      );
    } else if (code.isNotEmpty) {
      toastification.show(
        title: Text('code: $code, message:$message'),
        autoCloseDuration: const Duration(milliseconds: 2300),
        alignment: Alignment.topCenter,
        type: ToastificationType.error,
        style: ToastificationStyle.flatColored,
        showProgressBar: false,
      );
    }
  }

  static Future<Map<String, dynamic>> getTotalDeliveredAndRating(
      {required String driverID}) async {
    int totalDeliveries = 0;
    double averageRating = 0.0;

    var currentUser = firebaseAuth.currentUser?.uid;
    if (currentUser == null) {
      return {'error': 'User not logged in'};
    }

    try {
      // Fetch total completed deliveries
      QuerySnapshot deliverySnap = await fDataBase
          .collection("DeliveryRequests")
          .where("driverID", isEqualTo: driverID)
          .where("status", isEqualTo: "ended")
          .get();

      totalDeliveries = deliverySnap.size;

      // Skip cached rating to ensure accuracy - always calculate fresh
      Logger.i("Calculating fresh rating data for driver: $driverID");

      // If no cached rating, calculate from DriversRatings collection
      QuerySnapshot ratingSnap = await fDataBase
          .collection("DriversRatings")
          .where("driverId", isEqualTo: driverID)
          .get();

      Logger.i("Calculating rating from ${ratingSnap.size} ratings for driver: $driverID");

      // Convert QuerySnapshot to a List of Maps for background processing
      List<Map<String, dynamic>> ratingsData = ratingSnap.docs
          .map((doc) => doc.data() as Map<String, dynamic>)
          .toList();

      // Use compute() to calculate ratings on background thread
      Map<String, dynamic> calculationResult = await compute(
        _calculateRatingsInBackground,
        ratingsData,
      );

      averageRating = calculationResult['averageRating'] as double;
      int ratingCount = calculationResult['ratingCount'] as int;

      Logger.i("Final rating calculation for driver $driverID: Average=$averageRating, Deliveries=$totalDeliveries, RatingCount=$ratingCount");

      return {
        'totalDeliveries': totalDeliveries,
        'averageRating': averageRating,
      };
    } catch (e, stackTrace) {
      Logger.error("Error fetching data: $e \n$stackTrace");
      return {'error': e.toString()};
    }
  }

  // Method to force refresh rating data by bypassing cache
  static Future<Map<String, dynamic>> getTotalDeliveredAndRatingForceRefresh(String driverID) async {
    try {
      Logger.i("Force refreshing rating data for driver: $driverID");

      // Always calculate from scratch, bypassing any cached data
      QuerySnapshot deliverySnap = await fDataBase
          .collection("DeliveryRequests")
          .where("driverID", isEqualTo: driverID)
          .where("status", isEqualTo: "ended")
          .get();

      int totalDeliveries = deliverySnap.size;

      // Calculate rating from DriversRatings collection
      QuerySnapshot ratingSnap = await fDataBase
          .collection("DriversRatings")
          .where("driverId", isEqualTo: driverID)
          .get();

      Logger.i("Force refresh - Calculating rating from ${ratingSnap.size} ratings for driver: $driverID");

      // Convert QuerySnapshot to a List of Maps that can be passed to compute()
      List<Map<String, dynamic>> ratingsData = ratingSnap.docs
          .map((doc) => doc.data() as Map<String, dynamic>)
          .toList();

      // Use compute() to calculate ratings on background thread (isolate)
      // This prevents blocking the main thread with heavy calculations
      Map<String, dynamic> calculationResult = await compute(
        _calculateRatingsInBackground,
        ratingsData,
      );

      double averageRating = calculationResult['averageRating'] as double;
      
      Logger.i("Force refresh result - Average: $averageRating, Deliveries: $totalDeliveries");

      return {
        'totalDeliveries': totalDeliveries,
        'averageRating': averageRating,
      };
    } catch (e, stackTrace) {
      Logger.error("Error force refreshing data: $e \n$stackTrace");
      return {'error': e.toString()};
    }
  }

  // Static function to run in background isolate
  // Must be top-level or static, cannot access instance variables
  static Map<String, dynamic> _calculateRatingsInBackground(List<Map<String, dynamic>> ratingsData) {
    double totalRating = 0.0;
    int ratingCount = 0;

    for (var data in ratingsData) {
      if (data.containsKey("rating")) {
        double rating = (data["rating"] as num).toDouble();
        totalRating += rating;
        ratingCount += 1;
      }
    }

    // Calculate average rating - only if there are actual ratings
    double averageRating = ratingCount > 0 ? totalRating / ratingCount : 0.0;

    return {
      'averageRating': averageRating,
      'ratingCount': ratingCount,
    };
  }
}
