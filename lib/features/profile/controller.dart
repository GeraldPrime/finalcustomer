import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:swiftrun/common/utils/utils.dart';
import 'package:swiftrun/core/controller/session_controller.dart';
import 'package:swiftrun/global/global.dart';

class ProfileController extends GetxController {
  String _resolveCurrentUserId() {
    final firebaseUid = firebaseAuth.currentUser?.uid;
    if (firebaseUid != null && firebaseUid.isNotEmpty) {
      return firebaseUid;
    }

    if (Get.isRegistered<SessionController>()) {
      final sessionUid = SessionController.to.userData.userID;
      if (sessionUid != null && sessionUid.isNotEmpty) {
        return sessionUid;
      }
    }

    return "";
  }

  Future<List> getFaq() async {
    try {
      CollectionReference collectionReference = fDataBase.collection('FAQs');
      QuerySnapshot querySnapshot = await collectionReference.get();

      final faqData = querySnapshot.docs.map((value) {
        final data = value.data() as Map<String, dynamic>;

        log(data.toString());
        return data;
      }).toList();
      Logger.i(faqData);
      return faqData;
    } catch (e, stackTrack) {
      Logger.error("Error: $e", stackTrace: stackTrack);
      errorMethod('An error occured');
      return [];
    }
  }

  Future<Map<String, List<Map<String, dynamic>>>> fetchPaymentHistory() async {
    try {
      final userId = _resolveCurrentUserId();
      log("Fetching payment history for user: $userId");

      if (userId.isEmpty) {
        log("Resolved user id is empty, cannot fetch payment history");
        return {};
      }

      // Fetch both instant and scheduled deliveries.
      final QuerySnapshot allUserDeliveries = await fDataBase
          .collection('DeliveryRequests')
          .where("userID", isEqualTo: userId)
          .orderBy('dateCreated', descending: true)
          .get();

      final QuerySnapshot allScheduledDeliveries = await fDataBase
          .collection('ScheduleRequest')
          .where("userID", isEqualTo: userId)
          .orderBy('dateCreated', descending: true)
          .get();

      final List<QueryDocumentSnapshot> allDocs = [
        ...allUserDeliveries.docs.cast<QueryDocumentSnapshot>(),
        ...allScheduledDeliveries.docs.cast<QueryDocumentSnapshot>(),
      ];

      // Treat completed deliveries as paid history, including cash/wallet/card.
      final List<QueryDocumentSnapshot> allPayments = allDocs.where((doc) {
        final Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        final String status = (data['status'] ?? '').toString().toLowerCase();
        final bool paymentStatus = data['paymentStatus'] == true;
        final bool paymentVerified = data['paymentVerified'] == true;
        final bool isCompleted = status == 'ended';
        final bool hasKnownPaymentMethod = (data['paymentMethod'] ?? '').toString().isNotEmpty;
        return paymentStatus || paymentVerified || (isCompleted && hasKnownPaymentMethod);
      }).toList();

      log("Total user deliveries: ${allUserDeliveries.docs.length}");
      log("Total scheduled deliveries: ${allScheduledDeliveries.docs.length}");
      log("Filtered payments: ${allPayments.length}");

      // Group the payments by month and year
      Map<String, List<Map<String, dynamic>>> groupedPayments = {};

      for (var payment in allPayments) {
        final map = payment.data() as Map<String, dynamic>;
        final Timestamp ts = (map['dateCreated'] as Timestamp?) ?? Timestamp.now();
        var date = ts.toDate();
        var formattedDate = DateFormat.yMMMM().format(date); // "May 2023"

        Map<String, dynamic> paymentData = {
          ...map,
          'imageSent': map['imageSent'] ?? map['imageUrl'] ?? '',
        };

        if (!groupedPayments.containsKey(formattedDate)) {
          groupedPayments[formattedDate] = [];
        }
        groupedPayments[formattedDate]!.add(paymentData);
      }
      log("Payment history fetch complete. Grouped payments: ${groupedPayments.length} months");
      for (var month in groupedPayments.keys) {
        log("Month $month: ${groupedPayments[month]!.length} payments");
      }
      return groupedPayments;
    } catch (error, stackTrace) {
      Logger.error("Payment history fetch error: $error", stackTrace: stackTrace);
      // Return empty map instead of throwing to prevent UI crashes
      return {};
    }
  }
}
