/// The public VAPID key of the order alerts (v1.5 section 6). It is public by
/// design: browsers need it to subscribe. The private key and the alert key
/// live only in the Supabase function secrets and Vault.
library;

const vapidPublicKey = 'BE_XCuFLSIalhNC157Tw8oi29_y6sO6xlMuGCkKk9tTICzuauuucs65Zdm5F4l0p8R7U7XFTyGsesM0GV3Bdxoo';

/// False until the alerts are set up, then the card says so instead of offering Turn on.
bool get alertsSetUp => vapidPublicKey.isNotEmpty;
