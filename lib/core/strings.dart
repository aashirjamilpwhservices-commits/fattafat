// All interface text, in simple English, so Urdu can be added later.
// Functions are used where text includes a value.
// ignore_for_file: non_constant_identifier_names
import 'formatters.dart';

abstract final class S {
  static const appName = 'FattaFat';

  // Common
  static const call = 'Call';
  static const whatsapp = 'WhatsApp';
  static const callUs = 'Call us';
  static const whatsappUs = 'WhatsApp us';
  static const callToOrder = 'Call karke order karein';
  static const callOrWhatsapp = 'Call or WhatsApp us';
  static const orderByPhone = 'Or order by phone';
  static const tryAgain = 'Try again';
  static const cancel = 'Cancel';
  static const save = 'Save';
  static const saved = 'Saved';
  static const delete = 'Delete';
  static const edit = 'Edit';
  static const add = 'Add';
  static const close = 'Close';
  static const clear = 'Clear';
  static const back = 'Back';
  static const done = 'Done';
  static const undo = 'Undo';
  static const loading = 'Loading';
  static const optional = 'optional';
  static const goHome = 'Go to Home';
  static const open = 'Open';
  static const closed = 'Closed';
  static const unavailable = 'Unavailable';
  static const somethingWrong = 'Something went wrong. Please try again.';
  static const loadError = "We couldn't load this. Check your internet and try again.";
  static const required = 'Required';

  // Navigation
  static const navHome = 'Home';
  static const navCart = 'Your order';
  static const navOrders = 'My orders';
  static String cartWithCount(int n) => n == 0 ? 'Your order' : 'Your order, $n ${n == 1 ? 'item' : 'items'}';

  // Money and bill
  static const subtotal = 'Subtotal';
  static const deliveryFee = 'Delivery fee';
  static const total = 'Total';
  static const cashOnDelivery = 'Cash on delivery';
  static const cashOnDeliveryHelp = 'Pay the rider in cash when your order arrives.';
  static String fromPrice(String p) => 'From $p';

  // Home
  static String openUntil(String closes) => 'Open now, order until $closes';
  static const openNow = 'Open now';
  static const open24 = 'Open 24 hours';
  static String aboutMinutes(int m) => 'About $m min';

  // Home hero. Change these (and AppIcons.heroTiles) when other shop types launch.
  static const heroTitle = 'Bhook lagi?\nFattaFat mangwao.';
  static const heroText = 'Talagang ki dukanon se, aap ke darwaze par.';
  static String heroOpen(String closes) => 'Open now, until $closes';
  static String heroClosed(String opens) => 'Closed now. Opens at $opens';
  static const heroClosedForNow = 'Closed for now';
  static const heroNoRider = 'No rider available right now';
  // The line below the headline while customers can't order (v1.5 sections 1 and 3).
  static String closedLineHours(String when) => 'Abhi orders band hain. $when se order karein.';
  static const closedLineHand = 'Abhi orders band hain. Thori dair baad dobara dekhein.';
  static const noRiderLine = 'Abhi rider available nahi hai. Thori dair baad try karein.';
  static const noRiderShop = 'No rider available right now. Fill your cart and order when a rider is back.';
  static const noRiderCart = 'No rider available right now. Your cart is saved. Order when a rider is back.';
  static const riderBack = 'A rider is available again. You can order now.';
  static const howItWorks = 'How it works';
  static const step1 = 'Pick what you need';
  static const step1Help = 'From shops you know';
  static const step2 = 'We call to confirm';
  static const step2Help = 'In a few minutes';
  static const step3 = 'Pay cash at your door';
  static const step3Help = 'No card needed';
  static const whatDoYouNeed = 'What do you need?';
  static const allTypes = 'All';
  static const searchHome = 'Search items and shops';
  static const clearSearch = 'Clear search';
  static const searchShops = 'Shops';
  static const searchItems = 'Items';
  static String searchNoMatch(String q) => 'Nothing found for "$q"';
  static const picks = 'FattaFat picks';
  static const openNearYou = 'Shops near you';
  static const openingLater = 'Opening later';
  static String opensAtTime(String t) => 'Opens at $t';
  static String deliveryShort(String fee) => '$fee delivery';
  static String fromDelivery(String fee) => 'From $fee delivery';
  static String orderBarOne(String number, String status) => '$number, $status';
  static String ordersInProgress(int n) => '$n orders in progress';
  static const viewOrders = 'View';
  static String ordersWithCount(int n) => n == 0 ? 'My orders' : 'My orders, $n in progress';
  static const photoSquareTitle = 'Fit the photo in the square';
  static const photoHelp = 'Best: square, 1200 × 1200 px, JPG, PNG or WebP. At least 800 × 800 px.';
  static const photoSmall = 'This photo is smaller than 800 × 800 px. It may look blurred.';
  static const photoSafeArea = 'Keep names and logos inside the line';
  static const showWholePhoto = 'Show whole photo';
  static const photoPreview = 'Preview';
  static const photoPreviewCard = 'Shop card';
  static const photoPreviewItem = 'Item photo';
  static const photoReupload = 'Upload again for a better fit';
  static const zoomIn = 'Zoom in';
  static const zoomOut = 'Zoom out';
  static const zoom = 'Zoom';
  static const usePhoto = 'Use photo';
  static const track = 'Track';
  static const orderAgain = 'Order again';
  static String orderAgainDone(int n) => n == 1 ? '1 item added to your order' : '$n items added to your order';
  static String orderAgainSome(int n, int gone) =>
      '${orderAgainDone(n)}. ${gone == 1 ? '1 item is' : '$gone items are'} not available any more.';
  static const orderAgainNone = 'These items are not available right now.';
  static const shopGone = 'This shop is no longer available';
  static String inShop(String shop) => 'at $shop';
  static String noShopsOfType(String type) => 'No ${type.toLowerCase()} are open right now';
  static const noShopsOpen = 'All shops are closed right now. You can still look around.';

  // Footer
  static const footerAbout = 'Local delivery in Talagang. Order from the shops you know, and pay cash at your door.';
  static const footerContact = 'Contact';
  static const allShops = 'All shops';
  static const privacyLink = 'Privacy';

  // Find my order (order number + phone) and the details saved on this browser.
  static const findOrderTitle = 'Find my order';
  static const findOrderTitleNew = 'Already ordered?';
  static const findOrderTitleMore = "Can't see an order?";
  static const findOrderHelp =
      'Enter the order number and the phone number used for the order. If it was ordered for you, use your own number.';
  static String bothCanTrack(String receiver) =>
      'You and $receiver can both track this order with the order number and your own phone number.';
  static const forgotNumber = 'Forgot your order number?';
  static const askOnWhatsapp = 'Ask on WhatsApp';
  static String forgotNumberMessage(String? phone) =>
      'I forgot my order number.${phone == null ? '' : ' My phone number is $phone.'} Please send me my tracking link.';
  static const orderNumberLabel = 'Order number';
  static const orderNumberHint = 'FF-0014';
  static const enterOrderNumber = 'Enter the order number, such as FF-0014.';
  static const findOrderButton = 'Find order';
  static const findOrderNotFound = "We couldn't find an order with this number and phone.";
  static const findOrderTooMany = 'Too many tries. Please wait an hour or call us.';
  static const yourDetailsHelp = 'Saved here, so your next order is faster.';
  static const editDetails = 'Edit';
  static const clearDetails = 'Clear my details';
  static const clearDetailsTitle = 'Clear your details?';
  static const clearDetailsBody = 'Your name, phone, address and location will be removed. Your orders stay.';
  static const detailsCleared = 'Your details are cleared';
  static const saveDetails = 'Save details';
  static const detailsSaved = 'Details saved';
  static String dailyHours(String opens, String closes) => opens == closes ? open24 : 'Daily, $opens to $closes';
  static String copyright(int year) => '© $year FattaFat, Talagang';
  static const builtByPrefix = 'Built by ';
  static const footerShops = 'Shops';
  static const footerYourOrder = 'Your order';
  static const footerWhere = 'Where we deliver';
  static const footerPoint1 = 'We call to confirm every order';
  static const footerPoint2 = 'Follow your order live';
  static const footerPoint3 = 'Pay cash, no card needed';
  static String deliverArea(String km) => 'Talagang, up to $km km from the centre';
  static const checkMyLocation = 'Check my location';
  static const builtBy = 'PWH Services';
  static const builtByUrl = 'https://pwhservices.tech';
  static const whatsappWord = 'WhatsApp';

  // Privacy page
  static const privacyTitle = 'Privacy';
  static const privacyIntro = 'FattaFat saves only what it needs to deliver your order.';
  static const privacySaveTitle = 'What we save';
  static const privacySave =
      'Your name, phone number, address, map location and your orders. If you order for someone else, or send a parcel, their name and phone number too. For Buy for me, the shop receipt price and its photo.';
  static const privacyWhyTitle = 'Why';
  static const privacyWhy =
      'To call you to confirm, to bring your order to the right door, and to show you your past orders. We never sell your details or send you adverts.';
  static const privacyMapTitle = 'Maps';
  static const privacyMap =
      'The map uses OpenFreeMap and OpenStreetMap, and address search uses OpenStreetMap. When you search or move the pin, the place is sent to OpenStreetMap to find the address. Your name and phone are never sent.';
  static const privacyWhoTitle = 'Who sees it';
  static const privacyWho =
      'Our team, and the rider who brings your order. The rider gets a private link with the name, phone number and address of that one order, nothing more, and it stops working when the order is finished. Receipt photos are seen by our team, the rider and you.';
  static const privacyDeviceTitle = 'On your phone or computer';
  static const privacyDevice =
      'Your cart, location and sound setting are saved here. Clear my details in My orders removes your name, phone, address and location.';
  static const privacyDeleteTitle = 'Delete your details';
  static const privacyDelete = 'Call or WhatsApp us and we will delete your details.';
  static const comingSoon = 'Shops are coming soon';
  static String typeComingSoon(String type) => '$type are coming soon';
  static const comingSoonHelp = 'Message us on WhatsApp to hear when we start.';
  static const closedBrowseOnly = 'Closed now. You can still look around.';

  // Menu
  static String hours(String opens, String closes) => opens == closes ? open24 : '$opens to $closes';
  static const noMenu = 'This shop is still adding its items';
  static const restaurantNotFound = "We couldn't find this shop";
  static const oneItem = '1 item';
  static String nItems(int n) => '$n items';
  static String itemsAndTotal(int n, String total) => n == 1 ? '1 item, $total' : '$n items, $total';
  static const viewCart = 'View order';
  static const startNewCartTitle = 'Start a new cart?';
  static String startNewCartBody(String name) => 'Your cart has items from $name.';
  static const keepCart = 'Keep cart';
  static const startNewCart = 'Start new cart';
  static String addItem(String name) => 'Add $name';
  static const increase = 'Add one more';
  static const decrease = 'Remove one';
  static String removed(String name) => '$name removed';
  static const categories = 'Categories';

  // Cart
  static const cartTitle = 'Your order';
  static const cartEmptyPanel = 'Tap Add on any item.';
  static const cartEmpty = 'Nothing in your order yet';
  static const cartEmptyAction = 'See shops';
  static String addMore(String amount) => 'Add $amount more to order';
  static const checkout = 'Checkout';
  static const priceChangedMark = 'Price changed';
  static const nowUnavailable = 'No longer available. Remove it to continue.';
  static const cartChanged = 'Some items changed since you added them. Please check them below.';
  static String fromRestaurant(String name) => 'From $name';
  static const restaurantClosedCart = 'This shop is closed now. You can order when it opens.';

  // Checkout
  static const checkoutTitle = 'Checkout';
  static const yourDetails = 'Your details';
  static const payment = 'Payment';
  static const name = 'Name';
  static const phone = 'Phone';
  static const phoneHint = '03001234567';
  static const phoneAll11 = 'Enter all 11 digits';
  static const phoneStart03 = 'Start with 03, for example 03001234567';
  static const address = 'Address';
  static const addressHint = 'House, street, area';
  static const landmark = 'Landmark';
  static const landmarkHelp = 'Mosque, school or shop nearby';
  static const note = 'Note';
  static const noteHelp = 'For example: call at the gate';
  static String placeOrder(String total) => 'Place order, $total';
  static const placeOrderNoTotal = 'Place order';
  static const enterName = 'Enter your name';
  static const enterAddress = 'Enter your address';
  static String tooLong(int max) => 'Keep this under $max characters';
  static const networkFail = "Your internet dropped. Tap Try again. Your order won't be sent twice.";

  // place_order error messages
  static String errStoreClosed(String opens, String closes) =>
      opens == closes ? "We're closed right now." : "We're closed right now. We take orders from $opens to $closes.";
  static const errClosedForNow = "We're closed for now. Please try again later.";
  static const errRestaurantClosed = 'This shop just closed. Please choose another one.';
  static const errItemUnavailable = 'Something in your order just ran out. Please check the items above.';
  static const errPriceChanged = 'A price has changed. Please check the new total.';
  static String errBelowMin(String min) => 'The minimum order is $min.';
  static const errBadPhone = 'Start with 03, for example 03001234567';
  static const errMissingDetails = 'Please fill in your name and address.';
  static const errTooLong = 'Please shorten your address or note.';
  // Ordering for someone else
  static const forSomeoneElse = 'Order for someone else';
  static const receiverName = "Receiver's name";
  static const receiverPhone = "Receiver's phone";
  static String receiverPays(String total) => 'The receiver pays $total in cash. Please let them know.';
  static const receiverPaysCash = 'The receiver pays in cash. Please let them know.';
  static const enterReceiverName = "Enter the receiver's name";
  static const errReceiverDetails = "Please add the receiver's name and phone.";
  static const errBadReceiverPhone = "Check the receiver's number. Start with 03, for example 03001234567";
  static String errBadQuantity(int max) => 'For more than $max, please call us';
  static const errEmptyCart = 'Your cart is empty.';
  static const errTooManyOpen = "You already have orders waiting. We'll call you soon.";
  static const errNotSignedIn = 'Something went wrong. Please try again.';
  static const errUnknown = 'Something went wrong. Please try again or call us.';
  static const goToCart = 'Check the items';
  static const seeMyOrders = 'See my orders';
  static const chooseAnother = 'Choose another shop';

  // Confirmed
  static const orderPlaced = 'Order placed';
  static const orderNumber = 'Order number';
  static const wellCall = "We'll call you in a few minutes to confirm.";
  static const trackOrder = 'Track order';
  static const saveOnWhatsapp = 'Save link on WhatsApp';
  static const saveOnWhatsappHelp = 'Save this to track your order on any phone.';
  static const copy = 'Copy';
  static const numberCopied = 'Order number copied';
  static String whatsappSaveText(String number, String link) => 'My FattaFat order $number. Track it here: $link';

  // Tracking
  static const statusPlaced = 'Placed';
  static const statusConfirmed = 'Confirmed';
  static const statusOut = 'Out for delivery';
  static const stepOnTheWay = 'On the way';
  static const statusDelivered = 'Delivered';

  // Live order alerts
  static String alertConfirmed(String n) => 'Your order $n is confirmed. The shop is getting it ready.';
  static String alertOut(String n) => 'Your order $n is out for delivery.';
  static String alertDelivered(String n) => 'Your order $n was delivered. Did you get it?';
  static String alertCancelled(String n) => 'Your order $n was cancelled.';
  static String alertPlaced(String n) => 'We are checking your order $n again.';
  static const viewOrder = 'View';

  // Confirm delivery
  static const receivedButton = 'I received my order';
  static const receivedTitle = 'Did you receive your order?';
  static String receivedBody(String total) => 'Did you receive your order and pay $total?';
  static const yesReceived = 'Yes, received';
  static const notYet = 'Not yet';
  static const receivedDone = 'Thank you! Your order is marked as received.';
  static const receivedHelp = 'Tap this when you have your order.';
  static const cannotConfirm = "This order can't be confirmed now.";

  // Delivered, and what if it didn't arrive
  static const gotItTitle = 'Your order was delivered. Did you get it?';
  static const yesGotIt = 'Yes, I got it';
  static const noDidntGet = "No, I didn't get it";
  static const notReceivedTitle = "Didn't get your order?";
  static const notReceivedHelp = 'Tell us anything that helps us find it. You can leave this empty.';
  static const notReceivedNoteLabel = 'Note';
  static const sendReport = 'Send';
  static const checkingWithRider = "We're checking with the rider and will call you";
  static const callAboutOrder = 'Please call us about this order.';
  static String deliveredAsk(String total) => 'Has the rider handed over the order and collected $total?';
  static const deliveredAskTitle = 'Mark as delivered?';
  static const yesDelivered = 'Yes, delivered';
  static String notArrivedAttention(String number) => "$number: customer says it didn't arrive";
  static const notArrivedBadge = "Didn't arrive";
  static const notArrivedTitle = "Customer says it didn't arrive";
  static String customerNote(String note) => 'Customer note: $note';
  static const noCustomerNote = 'The customer left no note.';
  static const callCustomer = 'Call customer';
  static const backToOut = 'Go back to Out for delivery';
  static const problemSolved = 'Problem solved';
  static const problemSolvedDone = 'Marked as solved';
  static const reportedOrders = "Said it didn't arrive";
  static const reportedHelp = 'Orders still open. A report closes when it is solved.';

  // Reviews
  static const rateService = 'How was our service?';
  static const rateServiceHelp = 'Only FattaFat sees your review.';
  static const reviewComment = 'Anything to tell us?';
  static const sendReview = 'Send review';
  static const notNow = 'Not now';
  static const reviewThanks = 'Thanks for your review!';
  static const yourReview = 'Your review';
  static const chooseRating = 'Choose 1 to 5 stars';
  static const tapAStar = 'Tap a star';
  static String ofFive(int n) => '$n of 5';
  static String starsLabel(int n) => n == 1 ? '1 star' : '$n stars';
  static String ratingOutOf5(String r) => '$r out of 5';
  static String ratingWithCount(String r, int n) => '$r out of 5, from $n ${n == 1 ? 'review' : 'reviews'}';
  static const alreadyReviewed = 'You already reviewed this order.';
  static const cannotReview = 'You can review an order after it is delivered.';

  // Admin: reviews
  static const confirmedByCustomer = 'Confirmed by customer';
  static const customerReviewTitle = "Customer's review";
  static const staffReviewTitle = 'Rate this customer';
  static const staffOnly = 'Only staff can see this';
  static const staffNote = 'Private note';
  static const staffNoteHint = 'For example: paid on time, phone was off';
  static const saveRating = 'Save rating';
  static String history(int orders, int cancelled) =>
      'Ordered $orders ${orders == 1 ? 'time' : 'times'} before, cancelled $cancelled';
  static const staffRatingShort = 'Staff rating';
  static String cancelledCount(int n) => '$n cancelled';
  static const csvOrders = 'Orders';
  static const yes = 'Yes';
  static const no = 'No';
  static const csvOrder = 'Order';
  static const csvPlaced = 'Placed';
  static const csvStatus = 'Status';
  static const csvDistance = 'Distance (km)';
  static const csvCustomerRating = "Customer's rating";
  static const csvCustomerComment = "Customer's comment";
  static const navReviews = 'Reviews';
  static const reviewsTitle = 'Reviews';
  static const averageRating = 'Average rating';
  static const reviewsTotal = 'Reviews';
  static const allStars = 'All ratings';
  static const noReviews = 'No reviews yet.';
  static const noReviewsForFilter = 'No reviews with this rating.';
  static const noComment = 'No comment';

  // Admin dashboard
  static const goodMorning = 'Good morning';
  static const goodAfternoon = 'Good afternoon';
  static const goodEvening = 'Good evening';
  static const needsAttention = 'Needs attention';
  static const allClear = 'All clear';
  static const allCustomers = 'All customers';
  static const storeShort = 'Store';
  static const riderShort = 'Rider';
  static const ordersTodayLabel = 'Orders today';
  static const salesTodayLabel = 'Sales today';
  static const profitTodayLabel = 'Profit today';
  static const ratingTodayLabel = 'Rating today';
  static const chipAll = 'All';
  static const seeAllOrders = 'See all orders';
  static String seeAllNOrders(int n) => 'See all $n orders';
  static const noNewOrders = 'No new orders';
  static const noConfirmedOrders = 'No confirmed orders';
  static const noOutOrders = 'No orders out for delivery';
  static String stillOpenYesterday(int n) =>
      n == 1 ? '1 order still open from yesterday' : '$n orders still open from yesterday';
  static String stillOpenBefore(int n) =>
      n == 1 ? '1 order still open from before today' : '$n orders still open from before today';
  static const sinceYesterday = 'Since yesterday';
  static String sinceDay(String day) => 'Since $day';
  static const see = 'See';
  static const enter = 'Enter';
  static const toSeeProfit = 'To see your profit';
  static String starsCount(int n) => n == 1 ? '1 star' : '$n stars';
  static String lowRatingsWeek(int n) => n == 1 ? '1 low rating this week' : '$n low ratings this week';
  static const seeReviews = 'See reviews';
  static const openOrder = 'Open';
  static String moreThanYesterday(int n) => '$n more than yesterday';
  static String fewerThanYesterday(int n) => '$n fewer than yesterday';
  static String moneyMoreThanYesterday(String p) => '$p more than yesterday';
  static String moneyLessThanYesterday(String p) => '$p less than yesterday';
  static String higherThanYesterday(String r) => '$r higher than yesterday';
  static String lowerThanYesterday(String r) => '$r lower than yesterday';
  static const sameAsYesterday = 'Same as yesterday';
  static const noneYesterday = 'Nothing yesterday to compare';
  static const noReviewsToday = 'No reviews today';
  static const lastSevenDays = 'Last 7 days';
  static String barLabel(String day, int n) => '$day: ${n == 1 ? '1 order' : '$n orders'}';
  static const liveOrders = 'Live orders';
  static const groupNew = 'New';
  static const noLiveOrders = 'No live orders';
  static const setupTitle = 'Finish setting up';
  static String setupProgress(int done, int all) => '$done of $all done';
  static const setupHub = 'Set the start point on the map';
  static const setupFees = 'Check delivery rates';
  static const setupShop = 'Add your first shop';
  static const setupItem = 'Add your first item';
  static const setupPhotos = 'Add photos';
  static const setupOpen = 'Open the store once';
  static const doIt = 'Do it';
  static const dismiss = 'Dismiss';
  static const tapForSounds = 'Tap anywhere to turn on order sounds';
  static const orderSounds = 'Order sounds';
  static const orderSoundsOn = 'You will hear a tone when your order changes.';
  static const orderSoundsOff = 'Sound is off. You will still see the change here.';
  static const statusCancelled = 'Cancelled';
  static const orderCancelled = 'This order was cancelled';
  static const cancelledByYou = 'You cancelled this order';

  // The customer cancels (only while Placed)
  static const cancelWhy = 'Why? (optional)';
  static const customerCancelReasons = ['Changed my mind', 'Ordered by mistake', 'Taking too long', 'Other'];
  static const cancelledDone = 'Your order is cancelled';
  static const cannotCancel = 'This order is already confirmed. Please call us to cancel.';
  static const callToCancel = 'To cancel, please call us';
  static String cancelReason(String r) => 'Reason: $r';
  static const cancelledHelp = 'Call or WhatsApp us if you have a question.';
  static const notFound = "We couldn't find this order";
  static const pageNotFound = "We couldn't find this page";
  static const pageNotFoundHelp = 'The link may be old or mistyped.';
  static const notFoundHelp = 'Check the link, or call or WhatsApp us.';
  static const items = 'Items';
  static const needHelp = 'Need help with your order?';
  static String placedAt(String t) => 'Placed at $t';
  static String etaLine(int m) => 'Delivery in about $m min after we confirm';
  static String etaBy(String t) => 'Expected by about $t';
  static String qtyName(int q, String name, [String? unit]) =>
      shownUnit(unit) == null ? '$q × $name' : '$q × $name (${shownUnit(unit)})';
  static String perUnit(String unit) => ' · $unit';

  // My orders
  static const myOrdersTitle = 'My orders';
  static const noOrders = 'Your orders will show up here';
  static const noOrdersHelp =
      'Pick something from a shop near you. You can follow it here, from the shop to your door.';
  static const seeShops = 'See shops';
  static const inProgress = 'In progress';
  static const pastOrders = 'Past orders';
  static const details = 'Details';
  static const showMore = 'Show more';
  static String moreItems(int n) => '+$n more';
  static const stepPlacedLine = 'We will call you soon to confirm';
  static const stepConfirmedLine = 'The shop is getting it ready';
  static const stepOutLine = 'On the way to you';
  static const stepRiderOnWayToPickup = 'The rider is going to pick it up';
  static const stepRiderShopping = 'The rider is buying your items';

  // Location
  static const deliverTo = 'Deliver to';
  static String deliverToPlace(String p) => 'Deliver to: $p';
  static const setYourLocation = 'Set your location';
  static const change = 'Change';
  static const setLocationShort = 'Set';
  static const pinnedLocation = 'Pinned location';
  static const locationTitle = 'Set your location';
  static const moveMapHint = 'Move the map so the pin is on your home';
  static const moveMapHintPlace = 'Move the map so the pin is on the place';
  static const insideOurArea = 'Inside our area.';
  static const useMyLocation = 'Use my current location';
  static const searchPlace = 'Search for a place';
  static const searchHint = 'Street, mosque, school or area';
  static const search = 'Search';
  static const noPlacesFound = 'No places found. Try another name, or move the map.';
  static const searchFailed = "Search isn't working right now. Move the map or use your current location.";
  static const confirmLocation = 'Confirm location';
  static const findingAddress = 'Finding the address';
  static const addressUnknown = 'Address not found. You can type it at checkout.';
  static const checkingDelivery = 'Checking delivery';
  static const mapDidntLoad = "The map didn't load";
  static const mapCtrlScroll = 'Use Ctrl + scroll to zoom the map';
  static const mapCmdScroll = 'Use ⌘ + scroll to zoom the map';
  static const mapTwoFingers = 'Use two fingers to move the map';
  static const insideArea = 'Inside the delivery area. Each shop shows its own fee.';
  static String deliveryHere(String km, String fee) => '$km km away, delivery $fee';
  static String outOfRange(String radius, String km) =>
      'Sorry, we deliver within $radius km today. You are $km km away.';
  static const locationRequired = 'Please set your location on the map.';
  static const locationPermissionHelp = "We couldn't get your location. You can move the map to your home instead.";
  static String deliveryFeeIs(String fee) => 'Delivery $fee';
  static const mapLabel = 'Map';
  static const deliveryPin = 'Delivery pin';
  static const hubPin = 'Start point';
  static const setLocationForFee = 'Set your location to see the delivery fee';
  static const setLocationMid = 'Set location';

  // Admin: delivery area
  static const navDelivery = 'Delivery area';
  static const deliveryTitle = 'Delivery area';
  static const riderAvailable = 'Rider available';
  static const riderOnHelp = 'Customers can order.';
  static const riderOffHelp = 'Nobody can order. Customers can still look around.';
  static const riderOffMessage = 'Message when the rider is off';
  static const radiusToday = 'Radius today';
  static const radiusKm = 'Radius (km)';
  static String kmChip(num km) => '$km km';
  static String radiusTooBig(int max) => 'Enter a radius from 0.5 to $max km';
  static const hub = 'Start point';
  static const hubHelp = 'Where deliveries start. Drag the pin or tap the map.';
  static const hubDefaultNote = 'The pin starts at Talagang center. Please move it to the right place.';
  static const straightLineNote = 'Distance is a straight line from the start point. The road distance will be longer.';
  static const feesByDistance = 'Fees by distance';
  static const lastFeeNote = 'Beyond the last row, the last fee applies.';
  static String bandLine(String km, String fee) => 'Up to $km km: $fee';
  static const addFee = 'Add fee';
  static const editFee = 'Edit fee';
  static const upToKm = 'Up to (km)';
  static const feeRs = 'Fee (Rs)';
  static const keepOneFee = 'Keep at least one fee row.';
  static const bandExists = 'There is already a row for that distance.';
  static const deleteFee = 'Delete fee';
  static const saveDeliveryArea = 'Save delivery area';
  static String distanceKm(String km) => '$km km from the start point';
  static const openInGoogleMaps = 'Open in Google Maps';

  // Admin: shop categories (Garments) hold shops (Khan Garments), which hold
  // item categories (Shirts), which hold items (Blue shirt). Database names
  // still say "store type".
  static const shopType = 'Shop category';
  static const chooseShopType = 'Choose a shop category';
  static const addShopType = 'Add shop category';
  static const editShopType = 'Edit shop category';
  static const shopTypeName = 'Category name';
  static const shopTypeNameHint = 'For example: Restaurants, Garments, Grocery';
  static const icon = 'Icon';
  static const shopTypeActiveHelp = 'Turn off to hide this category and its shops';
  static const shopsPageHelp = 'Choose a category to see its shops.';
  static const typeHiddenBanner = "This category is hidden. Customers can't see its shops.";
  static const noShopTypes = 'No shop categories yet';
  static String typeHasShops(String type, int n) =>
      '$type has ${n == 1 ? '1 shop' : '$n shops'}. Move or delete ${n == 1 ? 'it' : 'them'} first.';
  static const typeNoShops = 'No shop is in this category. This can\'t be undone.';
  static const unitLabel = 'Size or pack';
  static const unitLabelHelp = 'For example 1 kg, 500 ml or 6 pieces';
  static const unitNumberOnly = 'Add what the number means, such as 8 pieces';
  static const unitNeedsFix = 'Fix size or pack';
  static const maxQuantity = 'Most of one item per order';
  static const maxQuantityHelp = 'Customers who want more are asked to call you.';
  static const enterQuantity = 'Enter a number from 1 to 999';
  static String quantityLimit(int max) => 'For more than $max, please call us';
  static const howMany = 'How many?';
  static const quantityFor = 'Quantity';
  static const largeOrder = 'Large order';
  static const largeOrderHelp = 'Confirm this order carefully on the phone.';
  static const allCategories = 'All';
  static String inCartCount(String name, int n) => n == 0 ? name : '$name, $n in your cart';
  static const featured = 'Show in FattaFat picks';
  static const featuredHelp = 'Shown on Home';

  // Items: one list of every item.
  static const itemsTitle = 'Items';
  static const searchItemsHint = 'Search items';
  static const allAvailability = 'Available or not';
  static const availabilityFilter = 'Availability';
  static const noItemsYet = 'No items yet';
  static const noItemsMatch = 'No items match';
  static const hiddenShop = 'Hidden shop';
  static String changePriceOf(String name) => 'Change the price of $name';
  static const noCategoriesYet = 'This shop has no item categories yet.';
  static const shopField = 'Shop';
  static const categoryField = 'Item category';
  static const chooseShop = 'Choose a shop';
  static const chooseCategory = 'Choose an item category';
  static const continueLabel = 'Continue';
  static const addPhotoHint = 'Add photo';
  static const nameTaken = 'That name is already used.';

  // Admin: login and shell
  static const adminTitle = 'FattaFat admin';
  static const signIn = 'Sign in';
  static const email = 'Email';
  static const password = 'Password';
  static const showPassword = 'Show password';
  static const hidePassword = 'Hide password';
  static const signInFailed = 'Email or password is wrong.';
  static String tooManyTries(int seconds) =>
      'Too many wrong tries. Please wait $seconds ${seconds == 1 ? 'second' : 'seconds'} before you try again.';
  static const notAdmin = "This account isn't an admin. Ask the owner to give it the admin role.";
  static const signOut = 'Sign out';
  static const enterEmail = 'Enter your email';
  static const enterPassword = 'Enter your password';
  static const navDashboard = 'Dashboard';
  static const navAdminOrders = 'Orders';
  static const navShops = 'Shops';
  static const navItems = 'Items';
  static const navSettings = 'Settings';
  static const navCustomers = 'Customers';
  static const navReports = 'Reports';
  static const navMore = 'More';

  // Admin: dashboard
  static const today = 'Today';
  static const storeSwitch = 'Store open';
  static String storeOpenHelp(String opens, String closes) =>
      opens == closes ? 'Customers can order at any time of day' : 'Customers can order from $opens to $closes';
  static const storeClosedHelp = 'Nobody can order until you switch it on again';
  static const enterCosts = 'Enter costs';
  static const needsCosts = 'Needs costs';
  static String missingCosts(int n) => n == 1 ? '1 order needs costs' : '$n orders need costs';

  // Admin: orders
  static const ordersTitle = 'Orders';
  static const tapToHear = 'Tap anywhere to hear new orders';
  static const soundOnLabel = 'Sound on';
  static const soundOffLabel = 'Sound off';
  static const soundTurnedOn = 'Sound is on. You will hear new orders.';
  static const soundTurnedOff = 'Sound is off. New orders will not ring.';
  static const openOrders = 'Open orders';
  static const offlineCustomer = "No internet. Your order is safe, this page updates when you're back.";
  static const offlineAdmin = "No internet. New orders can't arrive until you're back.";
  static const changedElsewhereTitle = 'Changed on another device';
  static const changedElsewhereBody =
      'Someone changed this while you were editing. Save your version over theirs, or cancel to see their change.';
  static const saveMine = 'Save mine';
  static String newOrdersTitle(int n) => '($n) New orders';

  // The new order banner: shown once, gone after 8 seconds.
  static String ordersWaiting(int n) => n == 1 ? '1 order waiting' : '$n orders waiting';
  static String newOrderBanner(String number, int waiting, {String kind = 'shop'}) {
    final what = switch (kind) {
      'parcel' => 'New parcel',
      'errand' => 'New errand',
      _ => 'New order',
    };
    return waiting <= 1 ? '$what $number' : '$what $number. ${ordersWaiting(waiting)}';
  }

  static String newOrdersBanner(int fresh, int waiting) => '$fresh new orders. ${ordersWaiting(waiting)}';

  // Settings: one more tone for a new order nobody opened.
  static const remindTitle = "Remind me if a new order isn't opened";
  static const remindHelp = 'Plays the tone one more time for that order, then stops.';
  static const remindOff = 'Off';
  static String remindAfter(int m) => '$m minutes';
  static const noOrdersAdmin = 'No orders here yet';
  static const allDates = 'All dates';
  static const todayOnly = 'Today';
  static const yesterday = 'Yesterday';
  static const last7 = 'Last 7 days';
  static String waiting(String t) => 'Waiting $t';
  static const selectOrder = 'Select an order to see it here';
  static const customer = 'Customer';
  static const delivery = 'Delivery';
  static const sendTracking = 'Send tracking link';
  static const sendTrackingAgain = 'Send tracking link again';
  static const trackingNotSent = 'Tracking link not sent';
  static String trackingSent(String when) => 'Tracking link sent $when';
  static String statusNow(String number, String status) => '$number is now $status';
  static const orderedBy = 'Ordered by';
  static const receiver = 'Receiver';
  static String callName(String name) => 'Call $name';
  static const adminCancelReasons = [
    'Customer changed their mind',
    'No answer',
    'Shop closed',
    'Item not available',
    'Too far',
    'Test order',
  ];
  static String trackingMessage(String name, String number, String link) =>
      'Hi $name, your FattaFat order $number is confirmed. Track it here: $link';
  static const copyForRider = 'Copy for rider';
  static const copied = 'Copied for rider';
  static const confirmOrder = 'Confirm';
  static const markOut = 'Send out';
  static const markDelivered = 'Mark delivered';
  static const goBackStep = 'Go back one step';
  static const cancelOrder = 'Cancel order';
  static const cancelOrderTitle = 'Cancel this order?';
  static const cancelReasonLabel = 'Reason';
  static const cancelReasonHelp = 'The customer can see this';
  static const keepOrder = 'Keep order';
  static const enterReason = 'Enter a reason';
  static const newBadge = 'New';
  static const forSomeoneElseBadge = 'For someone else';
  static const cancelledByCustomerBadge = 'Cancelled by customer';

  // Orders: one row of filters, three groups.
  static const searchOrdersHint = 'Name, phone or order number';
  static const allOrders = 'All orders';
  static const chooseDates = 'Choose dates';
  static const groupInProgress = 'In progress';
  static const groupFinished = 'Finished';
  static const groupNotArrived = "Customer didn't get it";
  static String newOutsideFilter(int n) => n == 1 ? '1 new order' : '$n new orders';
  static const show = 'Show';
  static const clearFilters = 'Clear filters';
  static const select = 'Select';
  static String selectedCount(int n) => '$n selected';
  static String noOrdersMatch(String? status, String? date) {
    final what = status == null ? 'orders' : '${status.toLowerCase()} orders';
    return 'No $what${date == null ? '' : ' ${date.toLowerCase()}'}';
  }

  static String ordersNoMatch(String q) => 'No orders match "$q"';
  static const moreActions = 'More actions';
  static const statusUpdated = 'Status updated';
  static const costsAndFeedback = 'Costs and feedback';
  static const foodCost = 'Shop cost';
  static const riderPay = 'Rider pay';
  static const whyUs = 'Why did the customer choose us?';
  static const privateNote = 'Private note';
  static const privateNoteHelp = 'Only admins see this';
  static const profit = 'Profit';
  static const profitPending = 'Enter shop cost and rider pay to see profit';
  static const cantEditItems =
      "Items can't be edited. If something ran out, cancel and ask the customer to order again.";
  static const orderNotFound = "We couldn't find this order";
  static const shopNotFound = "We couldn't find this shop. It may have been deleted.";
  static const typeNotFound = "We couldn't find this shop category. It may have been deleted.";
  static const noteLabel = 'Note';
  static const landmarkLabel = 'Landmark';
  static String riderText({
    required String number,
    required String name,
    required String restaurant,
    required String items,
    required String area,
    required String address,
    String? landmark,
    required String phone,
    String? map,
    required String cash,
    String? note,
  }) => [
    'FattaFat $number',
    'Shop: $restaurant',
    'Give to: $name',
    'Items:\n$items',
    'Deliver to: $address, $area',
    if (landmark != null) 'Landmark: $landmark',
    'Phone: $phone',
    if (map != null) 'Map: $map',
    if (note != null) 'Note: $note',
    'Cash to collect: $cash',
  ].join('\n');
  static String placedOn(String t) => 'Placed $t';

  // Admin: Shops (types, then shops, then one shop's items and details)
  static const shopsTitle = 'Shops';
  static const findShopByName = 'Find a shop by name';
  static const noShopFound = 'No shop with that name';
  static String shopCount(int n) => n == 1 ? '1 shop' : '$n shops';
  static const breadcrumbs = 'You are here';
  static const tabItems = 'Items';
  static const tabDetails = 'Details';
  static const noTypeShops = 'Shops without a category';
  static const addShop = 'Add shop';
  static const editType = 'Edit category';
  static const shopName = 'Shop name';
  static const shopNameHint = 'For example: Khan Garments';
  static const moveEarlier = 'Move earlier';
  static const moveLater = 'Move later';

  /// Words that already name a place, such as Restaurants or Super stores.
  static const _places = {
    'restaurant',
    'hotel',
    'bakery',
    'cafe',
    'café',
    'store',
    'shop',
    'mart',
    'supermarket',
    'pharmacy',
    'dhaba',
    'salon',
  };
  static String _plural(String w) => w.length > 1 && w.endsWith('y') && !'aeiou'.contains(w[w.length - 2])
      ? '${w.substring(0, w.length - 1)}ies'
      : '${w}s';

  /// A word in capitals (ABC) stays; every other word in small letters.
  static String _small(String w) => w.length > 1 && w == w.toUpperCase() && w != w.toLowerCase() ? w : w.toLowerCase();

  /// What one shop of a shop category is called, and many of them, decided
  /// by the category's last word: Restaurants → (restaurant, restaurants),
  /// Super stores → (super store, super stores), Garments → (garments shop,
  /// garments shops).
  static (String, String) shopNoun(String category) {
    final words = category.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map(_small).toList();
    if (words.isEmpty) return ('shop', 'shops');
    final last = words.last.toLowerCase();
    final place = _places.contains(last) ? last : _places.where((p) => _plural(p) == last).firstOrNull;
    final head = words.sublist(0, words.length - 1);
    if (place != null) return ([...head, place].join(' '), [...head, _plural(place)].join(' '));
    final name = words.join(' ');
    return ('$name shop', '$name shops');
  }

  /// The add button and the adding page's title: "Add restaurant", "Add garments shop".
  static String addOfType(String category) => 'Add ${shopNoun(category).$1}';
  static String noShopsInType(String category) => 'No ${shopNoun(category).$2} yet';
  static String shopTypeAdded(String category) => '$category was added. Now add the first ${shopNoun(category).$1}.';
  static String shopAdded(String shop) => '$shop was added. Now add what it sells.';
  static const stepAddItemCategory = 'Add an item category';
  static const stepAddItem = 'Add an item';
  static const noItemsHidden = "No items yet. Customers can't see it.";
  static String sameNameThere(String name, String place) => 'There is already a $name in $place. Add another one?';
  static const addAnother = 'Add another';
  static const changeName = 'Change the name';
  static const checkMarkedFields = 'Check the marked fields';
  static const leaveWithoutSaving = 'Leave without saving?';
  static const keepEditing = 'Keep editing';
  static const leave = 'Leave';
  static const priceAbove0 = 'Enter a price above 0';

  static const openToday = 'Open today';
  static const openTodayHelp = 'Turn off to pause orders for today';
  static const showInApp = 'Show in app';
  static const showInAppHelp = 'Turn off to hide the shop completely';
  static const restaurantPhone = 'Shop phone';
  static const restaurantPhoneHelp = 'For staff only. Customers never see it.';
  static const photo = 'Photo';
  static const choosePhoto = 'Choose photo';
  static const changePhoto = 'Change photo';
  static const removePhoto = 'Remove photo';
  static const opensAt = 'Opens at';
  static const closesAt = 'Closes at';
  static const deliveryMinutes = 'Delivery time (minutes)';
  static const deliveryMinutesHelp = 'An average. Customers see About 40 min';
  static const orderInList = 'Position on Home';
  static const orderInListHelp = '1 shows first';
  static const hideFromApp = 'Hide from app';

  // Delete: name the exact thing, say what goes with it, then ask.
  static String _short(String n) => n.length <= 24 ? n : '${n.substring(0, 23).trimRight()}…';
  static String deleteNamed(String n) => 'Delete ${_short(n)}';
  static String deleteTitle(String n) => 'Delete "$n"?';
  static String deleteCustomerTitle(String n) => 'Delete $n?';
  static String cantDeleteNow(String n) => '"$n" can\'t be deleted now';
  static String wasDeleted(String n) => '$n was deleted';
  static const cantUndo = 'This can\'t be undone.';
  static String _count(int n, String one) =>
      n == 1 ? '1 $one' : '$n ${one == 'item category' ? 'item categories' : '${one}s'}';
  static String _catsAndItems(int cats, int items) =>
      [if (cats > 0) _count(cats, 'item category'), if (items > 0) _count(items, 'item')].join(' and ');
  static String shopNoOrders(int cats, int items) {
    final what = _catsAndItems(cats, items);
    return 'This shop has no orders yet. ${what.isEmpty ? '' : 'Its $what will be deleted too. '}$cantUndo';
  }

  static String shopPastOrders(int delivered, int cancelled, int cats, int items) {
    final parts = [if (delivered > 0) '$delivered delivered', if (cancelled > 0) '$cancelled cancelled'].join(', ');
    final what = _catsAndItems(cats, items);
    final past = delivered + cancelled == 1 ? '1 past order' : '${delivered + cancelled} past orders';
    final they = delivered + cancelled == 1 ? 'It stays' : 'They stay';
    return 'This shop has $past: $parts. $they in your reports. '
        '${what.isEmpty ? '' : 'Its $what will be deleted. '}$cantUndo Do you still want to delete it?';
  }

  static String shopActiveOrders(List<String> numbers) => numbers.length == 1
      ? '1 order is in progress: ${numbers.first}. Finish or cancel it first.'
      : '${numbers.length} orders are in progress: ${numbers.join(', ')}. Finish or cancel them first.';
  static String categoryDeleteBody(int items) =>
      items == 0 ? 'It has no items. $cantUndo' : 'Its ${_count(items, 'item')} will be deleted too. $cantUndo';
  static const itemDeleteBody = 'Past orders keep its name and price. This can\'t be undone.';

  // Orders and customers can be deleted for good.
  static String deleteOrderTitle(String number) => 'Delete $number for good?';
  static String deleteOrdersTitle(int n) => 'Delete $n orders for good?';
  static String deleteDeliveredBody(String total, {bool several = false}) =>
      '${several ? 'Their' : 'Its'} $total also ${several ? 'leave' : 'leaves'} your sales and profit reports. $cantUndo';
  static const finishFirst = 'Finish or cancel this order first';
  static const seeOrders = 'See orders';
  static String ordersDeleted(int n) => n == 1 ? '1 order was deleted' : '$n orders were deleted';
  static String deleteCustomerBody(int orders, String total) =>
      'This removes the phone number, addresses and ${_count(orders, 'order')} ($total) for good, also from your reports.';
  static String customerActive(String name, int n) => n == 1
      ? '$name has 1 order in progress. Finish or cancel it first.'
      : '$name has $n orders in progress. Finish or cancel them first.';
  static const hidden = 'Hidden';
  static String uploading(int pct) => 'Uploading $pct%';
  static const photoTooBig = "This photo couldn't be made small enough. Try another one.";
  static const photoFailed = "The photo couldn't be uploaded. Try again.";
  static const enterNumber = 'Enter a number';

  // Admin: menu
  static const addCategory = 'Add item category';
  static const editCategory = 'Edit item category';
  static const categoryName = 'Item category name';
  static const categoryNameHint = 'For example: Shirts';
  static const addItemTitle = 'Add item';
  static const editItem = 'Edit item';
  static const itemName = 'Item name';
  static const price = 'Price (Rs)';
  static const description = 'Description';
  static const available = 'Available';
  static const saveAndAddAnother = 'Save and add another';
  static const noCategories = 'No item categories yet. Add one, such as Karahi, Cakes or Shirts.';
  static const noItemsInCategory = 'No items here yet';
  static const moveUp = 'Move up';
  static const moveDown = 'Move down';
  static const section = 'Item category';
  static String itemsCount(int n) => n == 1 ? '1 item' : '$n items';
  static String itemsSaved(int n) => n == 1 ? '1 item saved' : '$n items saved';

  static const area = 'Area';
  static const active = 'Active';

  // Admin: settings
  static const settingsTitle = 'Settings';
  static const minOrder = 'Minimum order (Rs)';
  static const contactNumber = 'Contact number';
  static const contactHelp = 'Shown to customers for calls and WhatsApp';
  static const preview = 'What customers see now';

  // Admin: order alerts (v1.5 section 6)
  static const alertsTitle = 'Order alerts on this device';
  static const alertsHelp = 'Get a notification for every new order, also when this page is closed.';
  static const alertsTurnOn = 'Turn on';
  static const alertsOn = 'On for this device';
  static const alertsSendTest = 'Send a test';
  static const alertsTurnOff = 'Turn off';
  static const alertsBlocked =
      "Notifications are blocked for this site. Allow them in the browser's site settings, then try again.";
  static const alertsWindows = 'Chrome must be running, also in the background.';
  static const alertsSound = "The sound follows this device's notification settings.";
  static const alertsNotSetUp = "Order alerts aren't set up yet";
  static const alertsUnsupported = "This browser can't show notifications. Open FattaFat admin in Chrome.";
  static const alertsIos = 'On iPhone and iPad, alerts work only from the Home Screen (iOS 16.4 or later):';
  static const alertsIosSteps = [
    'Tap Share.',
    'Tap Add to Home Screen.',
    'Open FattaFat admin from your Home Screen.',
    'Tap Turn on.',
  ];
  static const alertsDevices = 'Devices with alerts';
  static const alertsThisDevice = 'This device';
  static String alertsRemove(String label) => 'Remove $label';
  static const alertsTestSent = 'Test sent. It arrives in a few seconds.';
  static const alertsTurnedOn = 'Order alerts are on for this device';
  static const alertsTurnedOff = 'Order alerts are off for this device';
  static const alertsDeviceRemoved = 'Device removed';
  static const alertsFailed = "Order alerts couldn't be turned on. Please try again.";
  static const alertsOffTitle = 'Order alerts are off';
  static const alertsOffHelp = "You won't hear new orders when this page is closed";
  static const hoursTitle = 'Ordering hours';
  static const sameTime24h = 'Same opening and closing time means open 24 hours.';

  // Admin: customers
  static const customersTitle = 'Customers';
  static const searchCustomers = 'Search by phone or name';
  static const repeat = 'Repeat';
  static const noCustomers = 'No customers yet';
  static const noMatches = 'No customers match your search';
  static String ordersCount(int n) => n == 1 ? '1 order' : '$n orders';
  static String lastOrder(String d) => 'Last order $d';

  // Admin: reports
  static const reportsTitle = 'Reports';
  static const marketTest = 'Market test';
  static const deliveredOrders = 'Delivered orders';
  static const repeatCustomers = 'Repeat customers';
  static const repeatRate = 'Repeat rate';
  static const target30 = 'Target 30+';
  static const target20 = 'Target 20%+';
  static const resultReal = 'Demand is real, plan the full app';
  static const resultNoReturn = "People try it but don't return, find out why";
  static const resultWeak = 'Weak demand, study areas, items and times';
  static const resultStop = 'Under 10 delivered orders: stop';
  static const ordersPerDay = 'Orders per day';
  static const topItems = 'Top items';
  static const topAreas = 'Top areas';
  static const exportCsv = 'Export CSV';
  static const noData = 'No orders in this date range';
  static const day = 'Day';
  static const orders = 'Orders';
  static const deliveredShort = 'Delivered';
  static const cancelledShort = 'Cancelled';
  static const sales = 'Sales';
  static const quantity = 'Qty';
  static const item = 'Item';
  static const missingCostsShort = 'Missing costs';
  static const csvDownloaded = 'CSV downloaded';
  static const last30 = 'Last 30 days';
  static const allTime = 'All time';
  static String customersLine(int c) =>
      c == 1 ? '1 customer with a delivered order' : '$c customers with a delivered order';

  static String customersCount(int n) => n == 1 ? '1 customer' : '$n customers';
  static String deliveredCount(int n) => '$n delivered';
  static String repeatCustomersLine(int n) => n == 1 ? '1 repeat customer' : '$n repeat customers';
  static const noDelivered = 'No delivered orders in this date range';
  static const restaurant = 'Shop';

  // ---------- v2.0: Rates ----------
  static const navRates = 'Rates';
  static const ratesTitle = 'Rates';
  static const ratesNewOnly = 'New rates count for new orders only.';
  static const ratesShops = 'Delivery from shops';
  static const ratesRider = 'Rider pay';
  static const ratesParcel = 'Send a parcel';
  static const ratesErrand = 'Buy for me';
  static const ratesBaseFee = 'Base fee';
  static const ratesPerKm = 'Per km';
  static const ratesShopToCustomer = 'Shop to customer';
  static const ratesSecondShop = 'Second shop';
  static const ratesEachExtraShopHelp = 'For each extra shop';
  static const ratesMaxShops = 'Most shops in one order';
  static const ratesMaxGap = 'Most distance between shops';
  static const ratesRoad = 'Road distance';
  static const ratesRoadHelp = 'Straight line x this';
  static const ratesEachOrder = 'Each order';
  static const ratesWholeTrip = 'Whole trip from the office';
  static const ratesEachExtraShop = 'Each extra shop';
  static const ratesServiceFee = 'Service fee';
  static const ratesMostForItems = 'Most for items';
  static const ratesPaidFirstAbove = 'Paid first above';
  static const ratesParcelOn = 'Customers can send a parcel';
  static const ratesErrandOn = 'Customers can use Buy for me';
  static const ratesServiceOffHelp = 'Off: its slide and tile leave Home, and nobody can order it.';
  static const ratesExamples = 'Examples';
  static const ratesExamplesHelp = 'With the rates you typed';
  static const ratesCustomerPays = 'Customer pays';
  static const ratesRiderGets = 'Rider gets';
  static const ratesLeft = 'Left';
  static const ratesLoss = 'Loss';
  static const ratesExampleWorking = 'Working out the example';
  static const ratesSaved = 'Rates saved. New orders use them.';
  static const ratesOpen = 'Rates';
  static String ratesNear(String office, String customer) => 'Near: office $office km, customer $customer km';
  static String ratesMiddle(String office, String customer) => 'Middle: office $office km, customer $customer km';
  static String ratesFar(String office, String customer) => 'Far shop: office $office km, customer $customer km';
  static String ratesParcelExample(String km) => 'Parcel: office to pickup 1.3 km, trip $km km';
  static String ratesErrandExample(String km) => 'Buy for me: trip $km km';
  static const enterRupees = 'Enter an amount from 0 to 100,000';
  static const enterAmountAboveZero = 'Enter an amount from 1 to 100,000';
  static const enterRoadFactor = 'Enter a number from 1 to 3, like 1.3';
  static const enterMaxShops = 'Enter a number from 1 to 5';
  static const enterGapKm = 'Enter km from 0.1 to 50';

  // ---------- v2.0: shop location ----------
  static const shopLocation = 'Location';
  static const shopLocationHelp =
      'Tap the map or drag it to put the pin on the shop. The circle shows where it delivers.';
  static const shopRadius = 'Delivers up to (km)';
  static String shopRadiusHelp(String km) => 'Empty: the city radius, $km km';
  static const shopExtraFee = 'Extra delivery fee';
  static const shopExtraFeeHelp = 'For shops far from the office';
  static String shopRoadToOffice(String km) => 'About $km km by road from the office';
  static const shopLocationNotSet = 'Location not set';
  static const shopNoPinHelp = 'Without a pin the office location is used.';
  static const shopOutsideCity = 'This pin is outside the city circle. Customers there can\'t order.';
  static const shopClearPin = 'Remove pin';
  static const shopSetPin = 'Put the pin here';
  static const enterRadius = 'Enter km from 0.1 to 50, or leave it empty';

  // ---------- v2.0 Home, item sheet, items page ----------
  static const hero2Title = 'Kuch bhejna hai?\nRider bulao.';
  static const hero2Text = 'Hum aap se le kar un tak pohanchate hain.';
  static const hero3Title = 'Kuch mangwana hai?\nHum le aate hain.';
  static const hero3Text = 'List likhein, rider khareed kar pohancha dega.';
  static const sendParcel = 'Send a parcel';
  static const buyForMe = 'Buy for me';
  static const orderFromShops = 'Order from shops';
  static const orderFromShopsHelp = 'Food, bakery and more';
  static const sendParcelHelp = 'Door to door in Talagang';
  static const buyForMeHelp = 'We shop, you pay the receipt price';
  static String slideOf(int i, int n) => 'Slide $i of $n';
  static const pauseSlides = 'Pause';
  static const playSlides = 'Play';
  static const heroLabel = 'What FattaFat does';
  static const setLocationForFees = 'Set your location to see delivery fees';
  static const popularNearYou = 'Popular near you';
  static const itemsNearYou = 'Items near you';
  static const deals = 'Deals';
  static const deal = 'Deal';
  static const seeAll = 'See all';
  static String seeAllOf(String title) => 'See all, $title';
  static String wasPrice(String price) => 'was $price';
  static const noShopDelivers = 'No shop delivers to this location yet';
  static const noShopDeliversHelp = 'Try another location, or call us and we will help.';
  static const changeLocation = 'Change location';
  static const seeFullMenu = 'See full menu';
  static const orderNow = 'Order now';
  static const quantityLabel = 'Quantity';
  static const itemGone = "This item isn't available any more";
  static const itemGoneHelp = 'The shop may have changed its menu.';
  static const openTheShop = 'Open the shop';
  static const shopNoDeliver = "This shop doesn't deliver to your location";
  static const allItemsTitle = 'All items';
  static const sectionAll = 'All';
  static const sectionPopular = 'Popular';
  static const noItemsHere = 'No items here yet';
  static const noItemsHereHelp = 'Try another category, or clear the search.';
  static String searchNoMatchItems(String q) => 'Nothing matches "$q"';
  static String itemShopFee(String fee) => '$fee delivery';
  static const itemPageTitle = 'Item';

  // ---- v2.0 Your order, one page (section 3) and two shops (section 5)
  static const houseStreetShop = 'House, street or shop';
  static const houseStreetShopHint = 'House 12, Street 3';
  static const nearbyLandmark = 'Nearby landmark';
  static const nearbyLandmarkHint = 'Near Jamia Masjid';
  static const itemsLabel = 'Items';
  static String deliveryKm(String km) => 'Delivery, $km km';
  static String extraShops(int n) => n == 1 ? 'Second shop' : '$n more shops';
  static const payCashAtDoor = 'Pay cash at your door';
  static const needHelpShort = 'Need help?';
  static String shopDoesntDeliver(String shop) => "$shop doesn't deliver to this location";
  static const removeItsItems = 'Remove its items';
  static String removeShop(String shop) => 'Remove $shop';
  static String maxShopsAdd(int n, String shop) =>
      'One order can have items from $n ${n == 1 ? 'shop' : 'shops'}. Remove $shop to add this.';
  static String maxShopsCart(int n) => 'One order can have items from $n ${n == 1 ? 'shop' : 'shops'}.';
  static const tooManyShopsTitle = 'One more shop?';
  static const keep = 'Keep';
  static const remove = 'Remove';
  static const shopsTooFar = 'These shops are too far from each other for one order.';
  static String secondShopAdds(String fee) => 'Second shop adds $fee to delivery';
  static String priceChangedTotal(String total) =>
      'A price or the delivery fee has changed. The new total is $total. Tap Place order to order at this price.';
  static const shopClosedNow = 'Closed now';
  static String shopClosedRemove(String shop) => '$shop is closed now. Remove its items or order when it opens.';
  static const workingOutFee = 'Working out the delivery fee';
  static const feeWhenRider = 'Shown when a rider is free';
  static String itemsRemoved(String shop) => 'Items from $shop removed';
  static const fixToPlace = 'Please check what is marked above.';
  static const shopPreparing = 'Preparing';
  static const shopPicked = 'Picked up';
  static const shopCantDeliver = "Can't deliver";
  static String shopCancelledWhy(String reason) => "This shop couldn't deliver: $reason";
  // ---- v2.0 admin: two shops in one order
  static String shopCantDeliverButton(String shop) => "$shop can't deliver";
  static const shopCantDeliverTitle = "This shop can't deliver";
  static String shopCantDeliverBody(String shop) =>
      "$shop's items come off the order and the customer pays less. Tell the customer why.";
  static const removeShopItems = 'Remove its items';
  static const keepShop = 'Keep it';
  static const shopCancelReasons = ['Item ran out', 'Shop closed early', 'Shop too busy', 'Customer asked'];
  static String shopRemoved(String shop) => "$shop's items removed from the order";
  static const lastShopCancel = 'This is the last shop of the order. Cancel the whole order instead.';
  static const cannotCancelShop = 'This shop was already picked up, or the order has moved on.';
  static const officeKm = 'Office to first shop';
  static const tripKm = 'Shop to customer';
  static String kmValue(String km) => '$km km';
  static const feeParts = 'How the fee was worked out';
  static String feeBasePart(String base) => 'Base $base';
  static String feeKmPart(String km, String perKm) => '$km km × $perKm';
  static String feeShopPart(String fee) => 'Shop extra $fee';
  static String feeExtraShopPart(String fee) => 'Second shop $fee';
  static const feeSetByHand = 'Set by hand';

  // ---- v2.0 Rider bulao (section 6)
  static const riderTitle = 'Rider bulao';

  // Admin item form (v2.0)
  static const oldPrice = 'Old price';
  static const oldPriceHelp = 'Shown crossed out. The item is then in Deals.';
  static const oldPriceAbove = 'The old price must be more than the price';
  static const itemLive = 'Live';
  static const itemLiveHelp = 'Customers can see and order it.';
  static const itemDraftHelp = 'Draft: saved, but customers don\'t see it.';
  static const draftFilter = 'Drafts';
  static const draftBadge = 'Draft';
  static String publishCount(int n) => n == 0 ? 'Publish' : (n == 1 ? 'Publish 1 item' : 'Publish $n items');
  static String selectAllDrafts(int n) => n == 1 ? 'Select the draft' : 'Select all $n drafts';
  static String itemsPublished(int n) => n == 1 ? '1 item is live' : '$n items are live';
  static String selectNamed(String n) => 'Select $n';

  // Reports (v2.0)
  static const losses = 'Losses';
  static const byKind = 'Orders by kind';
  static const kindColumn = 'Kind';
  static const sourceColumn = 'From';
  static const sourceApp = 'App';
  static const sourcePhone = 'Phone';
  static const callTapsTitle = 'Call and WhatsApp taps';
  static const callTapsNote = 'These count taps on Call and WhatsApp, not real calls.';
  static const noCallTaps = 'No taps in this time.';
  static const screenColumn = 'Screen';
  static const calls = 'Calls';
  static const screenHome = 'Home';
  static const screenItems = 'All items';
  static const screenShop = 'Shop page';
  static const screenTracking = 'Order status';
  static const screenError = 'An error';
  static const screenOther = 'Other pages';

  // Phone order (v2.0 section 9)
  static const phoneOrder = 'Phone order';
  static const kindShopItems = 'Shop items';
  static const kindParcel = 'Parcel';
  static const kindErrand = 'Buy for me';
  static const customerPhone = "Customer's phone";
  static const customerName = "Customer's name";
  static String knownCustomer(String number) => 'Known number: filled in from $number. Check it with the customer.';
  static const searchItemsAnyShop = 'Search items from any shop';
  static const phoneOrderNoItems = 'Add at least one item';
  static const dontSpendMore = "Don't spend more than";
  static const pickupPin = 'Pick-up pin (optional)';
  static const shopOnMapOptional = 'Shop on the map (optional)';
  static const pinSet = 'Pin set';
  static const setPin = 'Set the pin';
  static const noPinByHand = 'No pin, set the fee by hand';
  static const phoneOrderPinOrHand = 'Set the delivery pin, or set the fee by hand';
  static const working = 'Working it out…';
  static const youPayAtMostAdmin = 'Customer pays at most';
  static const phoneOrderTotalNote = 'The saved total comes from the database and is shown after saving.';
  static const savePhoneOrder = 'Save order';
  static const phoneOrderClosedNote = 'The store is closed for customers. You can still take this order by phone.';
  static String phoneOrderSaved(String number, String total) => '$number saved, $total. It is Confirmed.';
  static String phoneOrderError(String code) => switch (code) {
    'BAD_PHONE' => 'Check the phone number: 11 digits, starting with 03.',
    'BAD_PICKUP_PHONE' => "Check the sender's phone number.",
    'MISSING_DETAILS' => 'Some details are missing. Check the marked fields.',
    'TEXT_TOO_LONG' => 'Some text is too long. Shorten the address or note.',
    'ITEM_UNAVAILABLE' => 'An item is no longer available. Remove it and add it again.',
    'RESTAURANT_CLOSED' => 'A shop is switched off. Remove its items.',
    'BAD_QUANTITY' => 'One item has too many. Lower the number.',
    'EMPTY_CART' => 'Add at least one item.',
    'LOCATION_REQUIRED' => 'Set the delivery pin, or set the fee by hand.',
    'PICKUP_REQUIRED' => 'Set the pick-up pin, or set the fee by hand.',
    'OUT_OF_RANGE' => 'This place is outside the delivery area.',
    'PICKUP_OUT_OF_RANGE' => 'The pick-up is outside the delivery area.',
    'SHOP_OUT_OF_RANGE' => "A shop doesn't deliver this far.",
    'SHOPS_TOO_FAR' => 'These shops are too far apart for one order.',
    'TOO_MANY_SHOPS' => 'Too many shops in one order.',
    'RIDER_UNAVAILABLE' => 'No rider is switched on. Switch one on in Delivery area, or set the fee by hand.',
    'SERVICE_OFF' => 'This service is switched off in Rates.',
    'BAD_AMOUNT' => 'Check the amount.',
    'AMOUNT_TOO_HIGH' => 'This is more than the most for items in Rates.',
    'NETWORK' => "Couldn't work out the fee. Check the internet.",
    _ => 'Something went wrong. Please try again.',
  };

  // Items from a file (v2.0 section 9)
  static const addFromFile = 'Add from a file';
  static const addFromFileTitle = 'Add items from a file';
  static String addFromFileFor(String shop) => 'Add items to $shop from a file';
  static const fileHelp =
      'A CSV file with the headings category, name and price. Unit and description can be added too. New items are saved as drafts, so customers don\'t see them until you publish them.';
  static const downloadSample = 'Download sample';
  static const chooseCsv = 'Choose a CSV file';
  static const readingFile = 'Reading the file…';
  static const checkingFile = 'Checking the items…';
  static const fileEmpty = 'This file has no items.';
  static const fileTooBig = 'This file is bigger than 2 MB. Split it into smaller files.';
  static const fileTooManyRows = 'This file has more than 1,000 items. Split it into smaller files.';
  static const fileNotText = 'This file couldn\'t be read. Save it as CSV and try again.';
  static String fileMissingHeading(String h) =>
      'The heading "$h" is missing. The first line must have category, name and price.';
  static const saveAsCsvFirst = 'Save it as CSV first';
  static const saveAsCsvSteps =
      '1. In Excel, choose File, then Save As.\n2. Choose "CSV UTF-8 (Comma delimited)" and save. Then choose that file here.';
  static const chooseAnotherFile = 'Choose another file';
  static String importAll(int n) => 'All $n';
  static String importNew(int n) => 'New $n';
  static String importNewPrice(int n) => 'New price $n';
  static String importSame(int n) => 'Same $n';
  static String importMistakes(int n) => 'Mistakes $n';
  static const colRow = 'Row';
  static String rowNumber(int n) => 'Row $n';
  static const colCategory = 'Category';
  static const colItem = 'Item';
  static const colPrice = 'Price';
  static const colWhatHappens = 'What happens';
  static const actNewPrice = 'New price';
  static const actNewDraft = 'New item, saved as a draft';
  static const actNewCategory = 'New item, new category';
  static const actSame = 'No change';
  static String importButton(int add, int price) {
    final parts = [
      if (add > 0) add == 1 ? 'add 1 item' : 'add $add items',
      if (price > 0) price == 1 ? 'change 1 price' : 'change $price prices',
    ];
    final t = parts.join(', ');
    return t.isEmpty ? 'Nothing to change' : '${t[0].toUpperCase()}${t.substring(1)}';
  }

  static const downloadMistakes = 'Download mistakes';
  static const mistakeHeading = 'mistake';
  static String mistakesSkipped(int n) =>
      n == 1 ? '1 row with a mistake will be skipped.' : '$n rows with mistakes will be skipped.';
  static String savedAsDrafts(int n) => n == 1 ? '1 item saved as a draft' : '$n items saved as drafts';
  static String pricesChanged(int n) => n == 1 ? '1 price changed' : '$n prices changed';
  static const publishAll = 'Publish all';
  static const checkThemFirst = 'Check them first';
  static const importNothingNew = 'No new items.';
  static String importErr(String code) => switch (code) {
    'NAME_MISSING' => 'The name is missing',
    'NAME_TOO_LONG' => 'The name is too long, 80 letters at most',
    'CATEGORY_MISSING' => 'The category is missing',
    'CATEGORY_TOO_LONG' => 'The category is too long, 60 letters at most',
    'PRICE_MISSING' => 'The price is missing',
    'PRICE_WRONG' => 'The price must be a number, like 250',
    'DESCRIPTION_TOO_LONG' => 'The description is too long, 300 letters at most',
    'UNIT_TOO_LONG' => 'The size or pack is too long, 30 letters at most',
    'TWICE_IN_FILE' => 'This item is in the file twice',
    'TWICE_IN_SHOP' => 'This shop has this item twice in this category. Change one of them first',
    _ => 'This row couldn\'t be read',
  };

  // Browser tab titles (v2.0).
  static const tabShop = 'Shop';
  static const tabTracking = 'Order status';
  static String tabTitle(String page) => '$page · FattaFat';
  static const whatIsIt = 'What is it?';
  static const whatIsItHint = 'Documents, a bag of clothes, a box';
  static const pickUpFrom = 'Pick up from';
  static const pickupPoint = 'Pick-up point';
  static const pickupAddress = 'Pick-up address';
  static const setPickup = 'Set the pick-up point';
  static const senderName = "Sender's name";
  static const senderPhone = "Sender's phone";
  static const receiverNameField = "Receiver's name";
  static const receiverPhoneField = "Receiver's phone";
  static const iAmSender = 'I am the sender';
  static const iAmReceiver = 'I am the receiver';
  static const whoPays = 'Who pays the rider?';
  static const payerSender = 'Sender, at pick-up';
  static const payerReceiver = 'Receiver, at delivery';
  static const choosePayer = 'Choose who pays';
  static const parcelRules = 'It must fit on a motorbike. No passengers, cash, jewellery, weapons or anything illegal.';
  static const whatToBuy = 'What should we buy?';
  static const whatToBuyHint = '2 kg sugar, 1 dozen eggs, 1 large bread';
  static const fromWhichShop = 'From which shop?';
  static const anyShop = 'Any shop';
  static const chooseOnMap = 'Choose on the map';
  static const shopOnMap = 'Shop on the map';
  static const shopNameOptional = "Shop's name";
  static const spendAtMost = "Don't spend more than";
  static String spendHelp(String max, String over) => 'Up to $max. Above $over you pay for the items first.';
  static const enterAmount = 'Enter an amount';
  static String amountTooHigh(String max) => 'The most is $max.';
  static const errandNotAllowed = 'Not allowed: prescription medicine, cigarettes or anything illegal.';
  static const errandReceipt =
      "You see the shop's receipt before you pay. If you order something and don't take it, you still owe its price.";
  static String payFirst(String amount) =>
      'We call you to confirm and tell you where to send $amount. The rider shops after it arrives.';
  static const priceOnReceipt = 'Price on the receipt';
  static String riderFeeKm(String km) => 'Rider fee, $km km';
  static const riderFee = 'Rider fee';
  static String youPayAtMost(String total) => 'You pay at most $total';
  static const youPayAtMostLabel = 'You pay at most';
  static const youPay = 'You pay';
  static const callARider = 'Call a rider';
  static const enterWhat = 'Say what it is';
  static const enterWhatBuy = 'Say what we should buy';
  static const enterSenderName = "Enter the sender's name";
  static const enterReceiverNameShort = "Enter the receiver's name";
  static const errServiceOff = 'This service is off right now. Please call us.';
  static const errPickupRequired = 'Please set the pick-up point on the map.';
  static const errPickupOutOfRange = "We don't pick up from there yet.";
  static const errBadPickupPhone = "The sender's phone must be 11 digits, starting with 03.";
  static const errBadAmount = 'Please enter how much we may spend.';
  static const riderDetailsHelp = 'Who is ordering. We call this number to confirm.';
  // Tracking words for parcels and errands
  static const stepRiderConfirmed = 'Rider confirmed';
  static const stepPickedUp = 'Picked up';
  static const stepItemsBought = 'Items bought';
  static const waitingForPayment = 'Waiting for payment';
  static const paymentReceived = 'Payment received';
  static const receipt = 'Receipt';
  static const realPrice = 'Price on the receipt';
  static const mostToSpend = 'Most to spend';
  static const parcelLabel = 'Parcel';
  static const errandLabel = 'Buy for me';

  // ---- v2.0 the rider's link (section 7)
  static String nPickups(int n) => n == 1 ? '1 pickup' : '$n pickups';
  static const riderPickUp = '1. Pick up';
  static const riderDeliver = '2. Deliver';
  static const riderBuy = '1. Buy';
  static const picked = 'Picked';
  static const notPicked = 'Not picked';
  static const map = 'Map';
  static const notSentYet = 'Not sent yet';
  static const sendingAgain = 'No internet. We send it when you are back online.';
  static const collectFromCustomerLabel = 'Collect from the customer';
  static const collectFromSenderLabel = 'Collect from the sender';
  static const giveBackLabel = 'Give back to the customer';
  static const nothingToCollect = 'Nothing to collect';
  static const collectAfterBuying = 'You see what to collect after you buy the items.';
  static const delivered = 'Delivered';
  static const pickUpEverythingFirst = 'Pick up everything first';
  static const buyFirst = 'Buy the items first';
  static String didYouCollect(String a) => 'Did you collect $a?';
  static String didYouGiveBack(String a) => 'Did you give back $a?';
  static const didYouHandOver = 'Did you hand it over?';
  static String yourPay(String a) => 'Your pay for this order: $a';
  static const deliveredThanks = 'Delivered. Thank you.';
  static String jobCancelled(String n) => 'Order $n was cancelled. You don\'t need to do anything.';
  static const linkNotWorking = "This link isn't working. Ask the office for a new one.";
  static const whatToBuyLabel = 'What to buy';
  static String spendUpTo(String a) => 'Spend at most $a';
  static const iBoughtIt = 'I bought it';
  static const receiptPrice = 'Price on the receipt';
  static const receiptPhoto = 'Photo of the receipt';
  static const takePhoto = 'Take a photo';
  static const retakePhoto = 'Take it again';
  static const receiptPhotoFailed = "The photo didn't upload.";
  static const savePriceOnly = 'Save the price without the photo';
  static const addReceiptPhoto = 'Add the receipt photo';
  static String overLimit(String a) => 'That is more than the most to spend ($a). Call the office first.';
  static const callOffice = 'Call the office';
  static const pickupFrom = 'From';
  static const parcelPayerSenderLine = 'The sender pays at pick-up';

  // ---- v2.0 admin: kinds, rider link, errand money (section 9)
  static const kindShop = 'Shop';
  static const allKinds = 'All kinds';
  static const kindPhone = 'Phone';
  static const riderCardTitle = 'Rider';
  static const riderNameLabel = "Rider's name";
  static const riderPhoneLabel = "Rider's phone";
  static const makeRiderLink = 'Send the rider link';
  static const saveNewRider = 'Send the new rider link';
  static const copyLink = 'Copy link';
  static const changeRider = 'Change rider';
  static const changeRiderHelp = 'A new rider gets a new link, and the old one stops working.';
  static const riderMissing = "Enter the rider's name and an 11-digit phone starting with 03.";
  static const riderNotConfirmed = 'Confirm the order first.';
  static const riderAdvanceNotPaid = 'Mark the payment as received first.';
  static String riderLinkMessage(String name, String number, String link) =>
      'Assalam o alaikum $name. FattaFat order $number. Open this link for the pick-up, the address and the cash: $link';
  static const notBoughtYet = 'Not bought yet';
  static String advanceTooLow(String a) => 'It must be at least $a.';
  static String overLimitAdmin(String a) => 'That is more than the most to spend ($a). Change the most to spend first.';
  static const limitTooHigh = 'That is more than the Buy for me limit on the Rates page.';
  static const cantChangeNow = "This can't be changed now.";
  static const changeLimitTitle = 'Change the most to spend';
  static const changeLimitHelp = 'Only after the customer agrees on the phone.';
  static const paymentFirst = 'Payment first';
  static const amountReceived = 'Amount received';
  static const markReceived = 'Received';
  static String receivedAmount(String a) => 'Received $a';
  static String waitingForAmount(String a) => 'Waiting for payment of $a';
  static const officeCash = 'Office cash given to the rider';
  static const cashReturned = 'Cash returned';
  static String cashReturnedAt(String when) => 'Cash returned $when';
  static const didntTake = "The customer didn't take it";
  static const didntTakeTitle = "The customer didn't take it";
  static const didntTakeBody = 'The order is cancelled, and what was spent counts as a loss in Reports.';
  static const didntTakeReason = "The customer didn't take it";
  static const didntTakeSaved = 'Cancelled and saved as a loss';
  static const lossLabel = 'Loss';
  static const lossHelp = 'Item price and rider pay. Change it if part was recovered.';
  static const advanceOnlyNext = 'Payment first next time for this number';
  static String returnAdvance(String a) => 'Return $a to the customer';
  static const advanceReturned = 'Returned';
  static String advanceReturnedAt(String a, String when) => '$a returned to the customer $when';
}
