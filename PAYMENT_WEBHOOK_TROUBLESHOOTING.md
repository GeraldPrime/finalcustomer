# Payment Webhook Troubleshooting Guide

## Problem Summary
After payment is made:
- ❌ "Pay Now" button doesn't disappear
- ❌ Customer and driver don't get notified
- ❌ Driver UI doesn't change from "awaiting payment" to "payment confirmed"

## Root Cause Analysis

The payment flow works as follows:
1. Customer clicks "Pay Now" → Paystack payment page opens
2. Customer completes payment → Paystack processes it
3. **Paystack sends webhook to Firebase Cloud Function** ← **CRITICAL STEP**
4. Webhook updates Firestore: `paymentStatus: true`, `paymentVerified: true`
5. Firestore listeners in both apps detect the change
6. UI updates automatically
7. FCM notifications sent to both customer and driver

**The issue is likely in step 3 - the webhook is not being triggered or is failing.**

---

## Solution Steps

### 1. Verify Paystack Webhook Configuration ⚠️ CRITICAL

#### Check Webhook URL in Paystack Dashboard:
1. Go to [Paystack Dashboard](https://dashboard.paystack.com/)
2. Navigate to: **Settings → API Keys & Webhooks**
3. Find your webhook URL - it should be:
   ```
   https://us-central1-swiftrun-c5bb0.cloudfunctions.net/paystackWebhook
   ```
   **OR** (if different region):
   ```
   https://[YOUR-REGION]-swiftrun-c5bb0.cloudfunctions.net/paystackWebhook
   ```

4. **Important**: Make sure you're in **TEST MODE** and the webhook is configured for test mode
5. Click "Test Webhook" to verify it's reachable

#### Verify Webhook Events:
- The webhook should listen for: `charge.success` and `charge.failed`
- Check if these events are enabled in Paystack settings

---

### 2. Check Firebase Cloud Functions Secret Key

The webhook uses a secret key stored in Firebase Secrets. Verify it's set correctly:

```bash
cd /Users/admin/Desktop/FinalYearProject/vlogx/functions

# Check if secret exists
firebase functions:secrets:access PAYSTACK_SECRET_KEY

# If it doesn't exist or is wrong, set it:
firebase functions:secrets:set PAYSTACK_SECRET_KEY
# Enter your test secret key: sk_test_05334fd652c93fec30a7f789eceaf5957a5e61fb
```

**Important**: The secret key in Firebase Secrets must match the one in your Paystack dashboard.

---

### 3. Verify Metadata is Being Sent Correctly

The webhook needs `deliveryId` in the metadata to update the correct document. Check if metadata is being sent:

#### In Customer App (`rider_details.dart`):
```dart
Payment().makePayment(
  context: context,
  amount: double.parse(state.tripAmount.toString()),
  secretKey: secretKey,
  userEmail: userData.email!,
  metadata: {
    'deliveryId': deliveryId,  // ← MUST BE PRESENT
    'isScheduled': 'false',   // or 'true' for scheduled
    'userEmail': userData.email!,
  },
  onSuccess: () {
    // Start listener
    widget.confirmPackageController.startPaymentVerificationListener(deliveryId);
  },
);
```

**Verify**:
- `deliveryId` is not null or empty
- `deliveryId` matches the actual Firestore document ID
- Metadata is passed correctly to Paystack

---

### 4. Check Firebase Cloud Functions Logs

View the webhook logs to see if it's being called:

```bash
cd /Users/admin/Desktop/FinalYearProject/vlogx/functions
firebase functions:log --only paystackWebhook
```

**Look for**:
- `=== WEBHOOK CALLED ===` - Webhook is being triggered
- `✅ Delivery ID found: [ID]` - Metadata is correct
- `✅ Payment verified for DeliveryRequests/[ID]` - Update successful
- `✅ Customer notification sent` - Notification sent
- `✅ Driver notification sent` - Notification sent

**If you see errors**:
- `❌ No deliveryId found in metadata` → Metadata not being sent
- `Invalid webhook signature` → Secret key mismatch
- `Method Not Allowed` → Wrong HTTP method (should be POST)

---

### 5. Test Webhook Manually

You can test the webhook using curl:

```bash
curl -X POST https://us-central1-swiftrun-c5bb0.cloudfunctions.net/paystackWebhook \
  -H "Content-Type: application/json" \
  -H "x-paystack-signature: [SIGNATURE]" \
  -d '{
    "event": "charge.success",
    "data": {
      "reference": "TEST-REF-123",
      "amount": 10000,
      "currency": "NGN",
      "metadata": {
        "deliveryId": "[YOUR-DELIVERY-ID]",
        "isScheduled": "false"
      }
    }
  }'
```

**Note**: You'll need to generate a valid signature. This is mainly for debugging.

---

### 6. Verify Firestore Listeners Are Active

#### Customer App:
The listener is started in `confirmation.con.dart`:
```dart
startPaymentVerificationListener(deliveryId)
```

This listens to: `DeliveryRequests/{deliveryId}` or `ScheduleRequest/{deliveryId}`

#### Driver App:
The listener is in `activities/controller.dart`:
```dart
fDataBase
  .collection(_requestCollection)
  .doc(_requestId)
  .snapshots()
  .listen((event) {
    final paymentVerified = result['paymentVerified'] as bool?;
    if (paymentVerified != null) {
      getPaymentStatus(paymentVerified);  // Updates UI
    }
  });
```

**Verify**:
- Listeners are started when payment is initiated
- Listeners are not being cancelled prematurely
- Firestore rules allow read access

---

### 7. Check FCM Token Storage

Notifications require FCM tokens to be stored in Firestore:

#### Customer Token:
- Stored in: `Customers/{userId}/userToken`
- Check if token exists and is valid

#### Driver Token:
- Stored in: `Drivers/{driverId}/userToken`
- Check if token exists and is valid

**Verify tokens exist**:
```javascript
// In Firebase Console → Firestore
// Check Customers collection
// Check Drivers collection
// Verify userToken field exists
```

---

### 8. Common Issues & Fixes

#### Issue 1: Webhook Not Being Called
**Symptoms**: No logs in Firebase Functions
**Solutions**:
- Verify webhook URL in Paystack dashboard
- Check if webhook is enabled for test mode
- Verify Firebase Functions are deployed:
  ```bash
  cd functions
  firebase deploy --only functions:paystackWebhook
  ```

#### Issue 2: Signature Verification Failing
**Symptoms**: `Invalid webhook signature` in logs
**Solutions**:
- Ensure Firebase Secret matches Paystack Secret Key
- Verify you're using the correct secret (test vs live)
- Re-set the secret:
  ```bash
  firebase functions:secrets:set PAYSTACK_SECRET_KEY
  ```

#### Issue 3: Metadata Missing
**Symptoms**: `❌ No deliveryId found in metadata`
**Solutions**:
- Verify metadata is passed in `Payment().makePayment()`
- Check metadata format (should be Map<String, dynamic>)
- Ensure `deliveryId` key is exactly `deliveryId` (case-sensitive)

#### Issue 4: Firestore Update Failing
**Symptoms**: Webhook called but document not updated
**Solutions**:
- Check Firestore security rules allow updates
- Verify collection name is correct (`DeliveryRequests` or `ScheduleRequest`)
- Check if document exists before update

#### Issue 5: UI Not Updating
**Symptoms**: Firestore updated but UI doesn't change
**Solutions**:
- Verify Firestore listeners are active
- Check if `paymentUIUpdateTrigger` is being incremented
- Ensure `Obx()` widgets are properly set up
- Check for errors in Flutter console

#### Issue 6: Notifications Not Received
**Symptoms**: Firestore updated but no notifications
**Solutions**:
- Verify FCM tokens exist in Firestore
- Check notification permissions are granted
- Verify notification channel is set up (Android)
- Check Firebase Cloud Messaging is enabled

---

## Step-by-Step Debugging Process

### Step 1: Make a Test Payment
1. Use Paystack test card: `4084084084084081`
2. CVV: Any 3 digits
3. Expiry: Any future date
4. PIN: Any 4 digits

### Step 2: Check Paystack Dashboard
1. Go to **Transactions** in Paystack dashboard
2. Find your test transaction
3. Check if webhook was sent:
   - Look for "Webhook" section
   - Check delivery status
   - View webhook response

### Step 3: Check Firebase Functions Logs
```bash
firebase functions:log --only paystackWebhook --limit 50
```

Look for:
- Webhook received
- Delivery ID found
- Payment verified
- Notifications sent

### Step 4: Check Firestore
1. Open Firebase Console → Firestore
2. Navigate to `DeliveryRequests/{deliveryId}`
3. Verify fields:
   - `paymentStatus: true`
   - `paymentVerified: true`
   - `paymentReference: [reference]`
   - `amountPaid: [amount]`

### Step 5: Check App Logs
- Customer app: Look for payment listener logs
- Driver app: Look for payment status updates

---

## Quick Fix Checklist

- [ ] Paystack webhook URL is correct in dashboard
- [ ] Webhook is enabled for test mode
- [ ] Firebase Secret `PAYSTACK_SECRET_KEY` is set correctly
- [ ] Secret key matches Paystack dashboard (test mode)
- [ ] Metadata includes `deliveryId` when making payment
- [ ] Firebase Functions are deployed
- [ ] Firestore security rules allow updates
- [ ] FCM tokens exist in `Customers` and `Drivers` collections
- [ ] Firestore listeners are started after payment
- [ ] Notification permissions are granted in apps

---

## Testing the Complete Flow

1. **Start with a clean state**:
   - Create a new delivery request
   - Note the `deliveryId`

2. **Make test payment**:
   - Click "Pay Now"
   - Use test card details
   - Complete payment

3. **Monitor in real-time**:
   - Paystack dashboard → Transactions → Webhook status
   - Firebase Functions logs
   - Firestore document updates
   - App UI changes

4. **Expected sequence**:
   ```
   Payment completed
   → Paystack sends webhook (within 1-2 seconds)
   → Firebase Function receives webhook
   → Firestore document updated
   → Firestore listeners trigger (both apps)
   → UI updates (Pay Now button disappears)
   → FCM notifications sent
   → Both apps receive notifications
   ```

---

## Emergency Manual Fix

If webhook is not working, you can manually update Firestore:

1. Go to Firebase Console → Firestore
2. Find the delivery document
3. Manually update:
   ```javascript
   {
     paymentStatus: true,
     paymentVerified: true,
     paymentReference: "[reference]",
     amountPaid: [amount],
     paymentDate: [timestamp],
     paymentMethod: "card"
   }
   ```
4. This will trigger the Firestore listeners and update the UI

---

## Contact Points

If issues persist:
1. Check Firebase Functions logs for detailed error messages
2. Check Paystack webhook delivery logs
3. Verify all configuration matches this guide
4. Test with a fresh delivery request

---

## Additional Notes

- **Test Mode**: Make sure you're using test keys and test cards
- **Webhook Delay**: Webhooks can take 1-5 seconds to arrive
- **Network Issues**: Ensure Firebase Functions have internet access
- **Region**: Verify your Firebase Functions region matches the webhook URL
