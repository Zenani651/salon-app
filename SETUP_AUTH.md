# Login, register and owner tools: one-time setup

1. Firebase console > Authentication > Sign-in method: enable **Email/Password** (and keep **Anonymous** for guests).
2. Firestore > Start collection `config` > document ID `ownerSetup` > field `code` (string) = a secret code only the owner knows.
3. Deploy the rules: `firebase deploy --only firestore:rules` (or paste firestore.rules into Firestore > Rules > Publish).
4. Run the app. The salon owner taps **Salon owner login > First time? Register as owner** and enters the code.
   Customers use **Create customer account** (or Continue as guest).

Owner dashboard: see all appointments, Confirm, Reschedule, Cancel, and Delete.
If a booking fails, the red message now shows the real error (also printed in the browser console).
