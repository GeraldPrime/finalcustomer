import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geoflutterfire2/geoflutterfire2.dart';
import 'package:get/get.dart';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:swiftrun/common/utils/geofire_assistant.dart';
import 'package:swiftrun/common/utils/logger.dart';
import 'package:swiftrun/core/controller/location_controller.dart';
import 'package:swiftrun/features/booking/model/nearby_driver_model.dart';
import 'package:swiftrun/features/booking/presentation/atoms/confirm_details/confirmation.con.dart';
import 'package:swiftrun/global/global.dart';

class GetNearByDriver {
  static StreamSubscription<List<DocumentSnapshot>>? _streamSubscription;
  static final controller = Get.put(ConfirmPackageController());

  // static void getActiveDriver() async {
  //   // Initialize GeoFlutterFire2
  //   GeoFlutterFire geo = GeoFlutterFire();
  //
  //   // Create a GeoFirePoint based on the provided position
  //   GeoFirePoint center = geo.point(
  //     latitude: LocationController.to.pickupLocation!.latitude!,
  //     longitude: LocationController.to.pickupLocation!.longitude!,
  //   );
  //   log("center ${center.latitude} ${center.longitude}");
  //   // Reference to the Firestore collection
  //   //final Query<Map<String, dynamic>> collection = fDataBase
  //   Query collection = fDataBase
  //       .collection('Drivers')
  //       .where('isDriverOnline', isEqualTo: true);
  //   QuerySnapshot querySnapshot = await collection.get();
  //   final result = querySnapshot.docs;
  //
  //   final data = result.map((e) => e.data()).toList();
  //
  //   Logger.i("{Data:: $data}");
  //
  //   // Create a GeoFlutterFire stream
  //
  //   GeoFireAssistant.stream = geo.collection(collectionRef: collection).within(
  //         center: center,
  //         radius: 500,
  //         field: 'geoPosition',
  //       );
  //   log("Streams ${GeoFireAssistant.stream}");
  //   // Listen to the stream
  //   _streamSubscription =
  //       GeoFireAssistant.stream.listen((List<DocumentSnapshot> documentList) {
  //     Logger.error("Stream received data: ${documentList.length} documents");
  //
  //     if (documentList.isEmpty) {
  //       Logger.error("No documents found within the specified radius.");
  //       controller.updateDriversFound(false);
  //     } else {
  //       controller.updateDriversFound(true);
  //       log("Is Not Empty");
  //     }
  //
  //     GeoFireAssistant.nearestDrivers.clear();
  //
  //     for (var doc in documentList) {
  //       Logger.error("Processing document ID: ${doc.id}");
  //
  //       if (doc.data() != null) {
  //         Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
  //
  //         if (data.containsKey('driversId') &&
  //             data.containsKey('geoPosition')) {
  //           // controller.updateDriversFound(true);
  //           // log("Is Not Empty");
  //           final GeoPoint position = data['geoPosition']['geopoint'];
  //           Logger.error('Lat ${position.latitude}');
  //           Logger.error('Lng ${position.longitude}');
  //           var result = CloseByDriverModel(
  //             driversId: data['driversId'].toString(),
  //             latitude: position.latitude,
  //             longitude: position.longitude,
  //           );
  //           Logger.error('LngR ${result.longitude}');
  //           Logger.error('LngR ${result.latitude}');
  //           GeoFireAssistant.nearestDrivers.add(result);
  //
  //           Logger.error(
  //               "Added driver: ${result.driversId}, at location: ${result.latitude}, ${result.longitude}");
  //           var con = Get.put(ConfirmPackageController());
  //           if (con.confirmPackageState.fetchedDriver.value == true) {
  //             for (var driver in GeoFireAssistant.nearestDrivers) {
  //               LatLng eachActiveDriverPosition =
  //                   LatLng(driver.latitude!, driver.longitude!);
  //
  //               LocationController.to.riderMaker.add(
  //                 Marker(
  //                   markerId: const MarkerId("Driver on Trip"),
  //                   position: eachActiveDriverPosition,
  //                   infoWindow: const InfoWindow(
  //                       title: "Active Driver", snippet: "Driver"),
  //                   icon: LocationController.to.carIcon!,
  //                   // BitmapDescriptor.defaultMarkerWithHue(
  //                   //     BitmapDescriptor.hueAzure),
  //                   rotation: 360,
  //                 ),
  //               );
  //
  //               Logger.error("Driver ID: ${driver.driversId}");
  //               Logger.error("Latitude: ${driver.latitude}");
  //               Logger.error("Longitude: ${driver.longitude}");
  //               Logger.error(
  //                 "Marker: ${LocationController.to.riderMaker}",
  //               );
  //             }
  //           }
  //         } else {
  //           Logger.error(
  //               "Document data is missing required fields: ${doc.data()}");
  //         }
  //       } else {
  //         Logger.error("Document data is null for document ID: ${doc.id}");
  //       }
  //     }
  //   }, onError: (error) {
  //     Logger.error("Stream error: $error");
  //   });
  // }

  static void getActiveDriver() async {
    GeoFlutterFire geo = GeoFlutterFire();

    GeoFirePoint center = geo.point(
      latitude: LocationController.to.pickupLocation!.latitude!,
      longitude: LocationController.to.pickupLocation!.longitude!,
    );

    // Get online and approved drivers only
    Query collection = fDataBase
        .collection('Drivers')
        .where('isOnline', isEqualTo: true)
        .where('isApproved', isEqualTo: true);

    // Discovery relies on the 50km radius check, which is sufficient to
    // separate regions (e.g., Malta vs Nigeria) without strict string matching.
    log("🔍 Searching for drivers within 50km radius...");

    GeoFireAssistant.stream = geo.collection(collectionRef: collection).within(
      center: center,
      radius: 50, // Reduced from 500km to 50km for smarter relevance
      field: 'geoPosition',
    );

    _streamSubscription = GeoFireAssistant.stream.listen((List<DocumentSnapshot> documentList) async {
      Logger.error("Stream received data: ${documentList.length} documents");

      if (documentList.isEmpty) {
        controller.updateDriversFound(false);
        return;
      }

      GeoFireAssistant.nearestDrivers.clear();

      // Process each driver and check availability
      for (var doc in documentList) {
        if (doc.data() != null) {
          Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

          if (data.containsKey('driversId') && data.containsKey('geoPosition')) {
            String driverId = data['driversId'].toString();

            // Check if driver is available (not busy with other deliveries)
            bool isAvailable = await checkDriverAvailability(driverId);

            final GeoPoint position = data['geoPosition']['geopoint'];

            var result = CloseByDriverModel(
              driversId: driverId,
              latitude: position.latitude,
              longitude: position.longitude,
            );

            // Add driver with availability info
            GeoFireAssistant.nearestDrivers.add(result);

            // Log availability status
            log("Driver $driverId: ${isAvailable ? 'Available' : 'Busy'}");
          }
        }
      }

      // Update UI with found drivers
      controller.updateDriversFound(GeoFireAssistant.nearestDrivers.isNotEmpty);

      // Update map markers if needed
      if (controller.confirmPackageState.fetchedDriver.value) {
        _updateDriverMarkers();
      }
    });
  }

// Add this method to check driver availability
  static Future<bool> checkDriverAvailability(String driverId) async {
    try {
      // First check if driver is online and approved
      final driverDoc = await fDataBase
          .collection("Drivers")
          .doc(driverId)
          .get();

      if (!driverDoc.exists) {
        log("Driver $driverId not found in database");
        return false;
      }

      var driverData = driverDoc.data() as Map<String, dynamic>;
      
      // Check approval status
      bool isApproved = driverData['isApproved'] ?? false;
      if (!isApproved) {
        log("Driver $driverId is not approved");
        return false;
      }
      
      // Check online status (only isOnline field)
      bool isOnline = driverData['isOnline'] ?? false;
      
      if (!isOnline) {
        log("Driver $driverId is offline (isOnline: $isOnline)");
        return false;
      }
      
      // Check if driver was active in the last 24 hours
      Timestamp? lastSeen = driverData['lastSeen'] as Timestamp?;
      if (lastSeen != null) {
        DateTime lastSeenDate = lastSeen.toDate();
        DateTime now = DateTime.now();
        Duration timeSinceLastSeen = now.difference(lastSeenDate);
        
        if (timeSinceLastSeen.inHours > 24) {
          log("Driver $driverId was last seen ${timeSinceLastSeen.inHours} hours ago (inactive)");
          return false;
        }
      }

      // Check if driver has any active deliveries
      final activeDeliveries = await fDataBase
          .collection("DeliveryRequests")
          .where("driverID", isEqualTo: driverId)
          .where("status", whereIn: ["accepted", "arrived", "onTrip"])
          .limit(1)
          .get();

      bool hasActiveDeliveries = activeDeliveries.docs.isNotEmpty;
      
      log("Driver $driverId - Online: true, Has Active Deliveries: $hasActiveDeliveries");
      
      return !hasActiveDeliveries; // Available if online and no active deliveries
    } catch (e) {
      log("Error checking driver availability: $e");
      return false; // Assume unavailable if error
    }
  }

  static void _updateDriverMarkers() {
    for (var driver in GeoFireAssistant.nearestDrivers) {
      LatLng eachActiveDriverPosition = LatLng(driver.latitude!, driver.longitude!);

      LocationController.to.riderMaker.add(
        Marker(
          markerId: MarkerId("driver_${driver.driversId}"),
          position: eachActiveDriverPosition,
          infoWindow: InfoWindow(
              title: "Driver ${driver.driversId}",
              snippet: "Available Driver"
          ),
          icon: LocationController.to.carIcon!,
          rotation: 360,
        ),
      );
    }
  }

  static void disposeGetActiveDriver() {
    _streamSubscription?.cancel();
    _streamSubscription = null;
    Logger.error("Stream subscription cancelled.");
  }
}

