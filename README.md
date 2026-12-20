# Fade

Fade is an Android Flutter app for customers, barbershop managers, and platform
admins. Firebase Authentication and Cloud Firestore provide accounts and data.
Cloudinary stores images; a Cloudflare Worker signs uploads so the Cloudinary
API secret stays off-device. The Worker avoids requiring Firebase Functions or
the Firebase Blaze plan.

## Firebase setup

The Android Firebase options and `google-services.json` are already configured
for project `fade-75313` and application ID `firebase.fade`.

1. In Firebase Console, enable Email/Password and Google under **Authentication
   → Sign-in method**. The Google provider and Android OAuth client must match
   the configured application ID and signing certificate fingerprints.
2. Create or select the Cloud Firestore database.
3. From the project root, deploy the included security rules and indexes:

   ```powershell
   firebase login
   firebase deploy --only firestore:rules,firestore:indexes --project fade-75313
   ```

4. An initial Admin has already been provisioned for project `fade-75313`.
   For a fresh project, create the Admin's account and, in Firestore Console,
   set `users/{uid}.role` to `admin`, `status` to `active`, and
   `assignedBarbershopId` to `null`. Public sign-up cannot grant administrative
   access.
   If an existing email/password account needs Google sign-in, sign in with
   email/password first, open its profile, and link the Google account using
   the same email address.
5. To add a Manager, have that user create an account and sign in once. In
   Admin → Managers, assign their Firebase UID to an active barbershop. Manager
   accounts are restricted by Firestore rules to that assigned shop.

No Firebase Functions are used. Booking creation and slot claiming use one
Firestore transaction; cancellation releases the slot in a transaction too.
Customers can reserve with **Pay in shop** and settle directly with the
barbershop at their appointment. Fade does not collect or verify that payment;
the booking's payment status remains `pending`. Online payment options are
recorded but not processed.

## Dashboard functionality and sample catalog

The Admin workspace provides live shop, booking, barber, customer, and recorded
service-value metrics, seven-day analytics, shop activation, manager assignment,
and recent booking summaries on its overview. The dedicated Admin Bookings and
Customers pages have been removed; customer totals remain visible in analytics.
Managers are scoped to their assigned shop and can manage its haircut catalog,
barber profiles, availability slots, appointments, and shop analytics. Customers
can discover
active shops, view each shop's own haircut list, save shops/haircuts/barbers,
open shop addresses in Google Maps, book available slots, and manage their
profile and booking history. Across all three roles, the former bottom
navigation has been replaced with an app-bar menu drawer for workspace
navigation.

To upload images, use the app's **Choose and upload image** button:

- Admin: open **Menu → Shops**, add/edit a shop, then upload its image.
- Manager: open **Menu → Haircuts** or **Menu → Barbers**, add/edit an entry,
  then upload its image.
- Customer: open **Menu → Profile** to upload a profile photo.

The app sends uploads through the configured signed Cloudinary Worker and saves
the resulting secure URL to the matching Firestore record. Do not share
Cloudinary API secrets. If you upload directly through Cloudinary instead, send
the image's **Secure URL** and tell me which shop, haircut, barber, or profile
it belongs to; never send API keys or secrets.

The live database includes six sample haircut styles and two sample barber
profiles for each of Fade and GoodTrim. Shop and haircut images now use the
provided Cloudinary assets matched to each shop and haircut name. Existing
barber profiles share the provided default Cloudinary profile image until
individual photos are added. Prices and durations are sample values. New shops
created in the app start inactive and must be activated by an Admin.
Deactivating a shop or catalog item is used instead of hard deletion so
existing booking history remains intact.

Availability is generated for a selected barber and date; managers can block
or reopen individual slots or the remaining available slots for a date.
Recurring schedules, reviews, promotions, loyalty rewards, and push delivery
are not currently implemented. Maps opens an external Google Maps search rather
than providing in-app distance-based discovery. Pay in shop is settled directly
with the shop; no GCash, Maya, card, or bank payment is initiated, and revenue
is counted as verified only when a booking is explicitly marked paid.

## Cloudinary uploads without Blaze

1. The signed upload preset `fade_signed_uploads` is configured in the
   Cloudinary account `gwyn`. The folder remains configurable so the Worker
   can sign an authorized folder for each user's role.
2. The Worker `fade-cloudinary-signer` is deployed to Cloudflare, and its
   Cloudinary API key and secret are stored as Worker secrets. To redeploy it:

   ```powershell
   cd cloudflare
   npm install
   npx wrangler login
   npx wrangler secret put CLOUDINARY_API_KEY
   npx wrangler secret put CLOUDINARY_API_SECRET
   npx wrangler deploy
   ```

   Enter credentials only in the Wrangler prompts. They must not be added to
   Flutter, source control, or chat. `wrangler.toml` already contains the
   Firebase project ID, Cloudinary cloud name, and preset name.
3. The app is preconfigured to use the deployed Worker. To use a different
   Worker URL, override it when running the app:

   ```powershell
   cd ..
   flutter run --dart-define=CLOUDINARY_SIGNER_URL=https://YOUR-WORKER.workers.dev
   ```

The Worker verifies the Firebase ID token, reads the caller's own Firestore
profile, and only signs a folder permitted for that role. Cloudinary uploads
return a secure image URL and public ID; app records store the URL.

## Android release signing

Debug builds need no signing setup. Before distributing a release build, create
your own Android upload keystore and keep it out of source control. Place the
keystore at `android/app/upload-keystore.jks` and create
`android/key.properties` with:

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=YOUR_KEY_ALIAS
storeFile=upload-keystore.jks
```

The release build uses this file when present. Without it, release output is
unsigned and should not be distributed. Never commit the keystore or
`key.properties`.

## Running and testing

```powershell
flutter pub get
flutter test
flutter run
```

To run the Firestore security and simultaneous-booking tests, install Node.js,
the Firebase CLI, and run:

```powershell
npm --prefix tests/firestore install
npm --prefix tests/firestore test
```

The app is preconfigured with the deployed signing Worker URL. Image uploads
require an internet connection and a valid Firebase session; an unavailable or
unauthorized Worker is reported as an upload failure. Firestore rules are in
`firestore.rules`; `firestore.indexes.json` contains the compound indexes used
by the app.
