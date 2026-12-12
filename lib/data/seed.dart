import '../core/utils/format.dart';
import 'models.dart';

abstract final class AppImages {
  static const String officialLogo = 'assets/images/officiel.png';
  static const String secondaryLogo = 'assets/images/secondary_logo.png';
  static const String casablanca = 'assets/images/casablanca-pitch.jpg';
  static const String action = 'assets/images/action.jpg';
  static const String ball = 'assets/images/ball.jpg';
  static const String tangier = 'assets/images/tangier.jpg';
  static const String rabat = 'assets/images/rabat-indoor.jpg';
  static const String aerial = 'assets/images/marrakech-aerial.jpg';

  static const List<String> photoLibrary = [
    casablanca,
    tangier,
    rabat,
    aerial,
    action,
  ];
}

const Map<PermKey, String> permLabels = {
  PermKey.bookings: 'View schedule & bookings',
  PermKey.requests: 'Accept or reject requests',
  PermKey.walkins: 'Register walk-ins',
  PermKey.checkin: 'Check-in & attendance',
  PermKey.revenue: 'View revenue & analytics',
  PermKey.settings: 'Pricing & business settings',
};

const List<PlanInfo> plansList = [
  PlanInfo(
    id: PlanId.starter,
    name: 'Starter',
    monthly: 99,
    tagline: 'For a single pitch getting online',
    pitches: 1,
    staff: 1,
    features: [
      'Marketplace listing',
      'Booking requests',
      'Calendar & walk-ins',
      'Basic reviews',
    ],
  ),
  PlanInfo(
    id: PlanId.pro,
    name: 'Pro',
    monthly: 199,
    tagline: 'For growing venues with a team',
    pitches: 3,
    staff: 5,
    features: [
      'Everything in Starter',
      'Staff accounts & roles',
      'Dynamic & peak pricing',
      'Revenue analytics',
      'Customer CRM',
    ],
  ),
  PlanInfo(
    id: PlanId.business,
    name: 'Business',
    monthly: 399,
    tagline: 'For multi-pitch sports complexes',
    pitches: 99,
    staff: 99,
    features: [
      'Everything in Pro',
      'Unlimited pitches & staff',
      'Multi-venue management',
      'Advanced reports & exports',
      'Priority support',
    ],
  ),
];

PlanInfo planById(PlanId id) => plansList.firstWhere((p) => p.id == id);

int yearlyPrice(int monthly) => (monthly * 10).round();

const List<String> cities = [
  'Casablanca',
  'Rabat',
  'Marrakech',
  'Tangier',
  'Tetouan',
];

const List<PitchFormat> formats = [
  PitchFormat.f5v5,
  PitchFormat.f6v6,
  PitchFormat.f7v7,
  PitchFormat.f11v11,
];

const List<String> facilities = [
  'Floodlights',
  'Parking',
  'Changing rooms',
  'Showers',
  'Café',
  'Wi-Fi',
  'Bibs & balls',
  'Covered',
];

const List<String> weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const PlayerProfile seedMe = PlayerProfile(
  id: 'u1',
  name: 'Youssef Benali',
  phone: '+212 6 61 23 45 78',
  email: 'youssef.benali@gmail.com',
  city: 'Casablanca',
  position: 'Midfielder',
);

const int _hourMs = 3600000;
const int _dayMs = 24 * _hourMs;

List<Pitch> buildSeedPitches(int t0) => [
      const Pitch(
        id: 'p1',
        name: 'Atlas Football',
        city: 'Casablanca',
        area: 'Ain Diab',
        address: 'Bd de la Corniche, Ain Diab',
        format: PitchFormat.f5v5,
        surface: 'FIFA Quality synthetic',
        price: 200,
        peakPrice: 250,
        weekendPrice: 280,
        peakFrom: 19,
        rating: 4.9,
        reviewCount: 128,
        distance: 1.2,
        images: [AppImages.casablanca, AppImages.action, AppImages.rabat],
        facilities: [
          'Floodlights',
          'Parking',
          'Changing rooms',
          'Showers',
          'Café',
          'Bibs & balls',
        ],
        open: '08:00',
        close: '00:00',
        status: PitchStatus.published,
        tenantId: 't1',
        x: 38,
        y: 44,
        phone: '+212 5 22 39 14 20',
        description:
            'Rooftop 5-a-side pitch overlooking the Corniche. Premium FIFA Quality turf, LED floodlights and a friendly front desk. Bibs and match balls included with every booking.',
      ),
      const Pitch(
        id: 'p5',
        name: 'Green Field 7v7',
        city: 'Casablanca',
        area: 'Maarif',
        address: '42 Rue Ibnou Mounir, Maarif',
        format: PitchFormat.f7v7,
        surface: 'Hybrid synthetic',
        price: 240,
        peakPrice: 280,
        weekendPrice: 300,
        peakFrom: 19,
        rating: 4.5,
        reviewCount: 64,
        distance: 2.8,
        images: [AppImages.action, AppImages.casablanca, AppImages.tangier],
        facilities: ['Floodlights', 'Changing rooms', 'Showers', 'Bibs & balls'],
        open: '09:00',
        close: '00:00',
        status: PitchStatus.published,
        tenantId: 't1',
        x: 62,
        y: 30,
        phone: '+212 5 22 39 14 20',
        description:
            'A spacious 7-a-side field in the heart of Maarif, ideal for company leagues and weekly matches. Wide run-offs and newly installed lighting.',
      ),
      const Pitch(
        id: 'p2',
        name: 'City Soccer Arena',
        city: 'Rabat',
        area: 'Agdal',
        address: 'Av. Fal Ould Oumeir, Agdal',
        format: PitchFormat.f5v5,
        surface: 'Indoor synthetic',
        price: 180,
        peakPrice: 220,
        weekendPrice: 240,
        peakFrom: 19,
        rating: 4.6,
        reviewCount: 92,
        distance: 3.4,
        images: [AppImages.rabat, AppImages.casablanca, AppImages.action],
        facilities: ['Covered', 'Floodlights', 'Changing rooms', 'Wi-Fi', 'Café'],
        open: '10:00',
        close: '00:00',
        status: PitchStatus.published,
        tenantId: 't2',
        x: 24,
        y: 66,
        phone: '+212 5 37 68 22 10',
        description:
            'Covered indoor arena — play in any weather. Climate-controlled, with a lounge café and live match screens.',
      ),
      const Pitch(
        id: 'p3',
        name: 'Champions Arena',
        city: 'Marrakech',
        area: 'Hivernage',
        address: 'Av. Echouhada, Hivernage',
        format: PitchFormat.f11v11,
        surface: 'Natural grass',
        price: 260,
        peakPrice: 300,
        weekendPrice: 300,
        peakFrom: 18,
        rating: 4.8,
        reviewCount: 156,
        distance: 4.1,
        images: [AppImages.aerial, AppImages.tangier, AppImages.casablanca],
        facilities: ['Floodlights', 'Parking', 'Changing rooms', 'Showers', 'Café'],
        open: '08:00',
        close: '23:00',
        status: PitchStatus.published,
        tenantId: 't3',
        x: 72,
        y: 62,
        phone: '+212 5 24 43 90 11',
        description:
            'Full-size natural grass pitch surrounded by palms. Perfect for 11-a-side tournaments and academy sessions.',
      ),
      const Pitch(
        id: 'p4',
        name: 'Tangier Sports Club',
        city: 'Tangier',
        area: 'Malabata',
        address: 'Route de Malabata',
        format: PitchFormat.f7v7,
        surface: 'Synthetic turf',
        price: 220,
        peakPrice: 260,
        weekendPrice: 260,
        peakFrom: 19,
        rating: 4.7,
        reviewCount: 81,
        distance: 2.1,
        images: [AppImages.tangier, AppImages.action, AppImages.aerial],
        facilities: ['Floodlights', 'Parking', 'Changing rooms', 'Bibs & balls'],
        open: '09:00',
        close: '00:00',
        status: PitchStatus.published,
        tenantId: 't4',
        x: 50,
        y: 20,
        phone: '+212 5 39 32 77 45',
        description:
            'Sea-view 7v7 pitch above the bay of Tangier. Floodlit every evening with ample free parking.',
      ),
      const Pitch(
        id: 'p6',
        name: 'Tetouan Five',
        city: 'Tetouan',
        area: "M'hannech",
        address: "Bd Mohammed V, M'hannech",
        format: PitchFormat.f6v6,
        surface: 'Synthetic turf',
        price: 150,
        peakPrice: 180,
        weekendPrice: 190,
        peakFrom: 19,
        rating: 4.2,
        reviewCount: 37,
        distance: 5.6,
        images: [AppImages.rabat, AppImages.tangier, AppImages.action],
        facilities: ['Floodlights', 'Changing rooms', 'Parking'],
        open: '10:00',
        close: '23:00',
        status: PitchStatus.published,
        tenantId: 't5',
        x: 16,
        y: 34,
        phone: '+212 5 39 71 10 08',
        description:
            'Affordable neighborhood 6-a-side pitch, popular for after-work games and youth training.',
      ),
      Pitch(
        id: 'p7',
        name: 'Océan Foot Center',
        city: 'Rabat',
        area: 'Hay Riad',
        address: 'Av. Annakhil, Hay Riad',
        format: PitchFormat.f7v7,
        surface: 'Synthetic turf',
        price: 210,
        peakPrice: 250,
        weekendPrice: 260,
        peakFrom: 19,
        rating: 0,
        reviewCount: 0,
        distance: 6.2,
        images: const [AppImages.tangier, AppImages.rabat],
        facilities: const ['Floodlights', 'Parking', 'Changing rooms', 'Café'],
        open: '09:00',
        close: '00:00',
        status: PitchStatus.pending,
        tenantId: 't6',
        x: 82,
        y: 40,
        phone: '+212 6 70 12 34 56',
        submittedAt: t0 - 2 * _hourMs,
        description:
            'Brand-new 7v7 complex opening in Hay Riad with two floodlit pitches and a rooftop café.',
      ),
    ];

List<TimelineEntry> _tl(BookingStatus status, int created) {
  final list = <TimelineEntry>[
    TimelineEntry(label: 'Booking requested', at: created),
  ];
  if (status == BookingStatus.confirmed ||
      status == BookingStatus.checkedIn ||
      status == BookingStatus.completed ||
      status == BookingStatus.noShow) {
    list.add(TimelineEntry(
      label: 'Confirmed by venue',
      at: created + (0.3 * _hourMs).round(),
    ));
  }
  if (status == BookingStatus.rejected) {
    list.add(TimelineEntry(
      label: 'Declined by venue',
      at: created + (0.4 * _hourMs).round(),
    ));
  }
  if (status == BookingStatus.cancelled) {
    list.add(TimelineEntry(
      label: 'Cancelled by player',
      at: created + 5 * _hourMs,
    ));
  }
  if (status == BookingStatus.checkedIn || status == BookingStatus.completed) {
    list.add(TimelineEntry(
      label: 'Checked in at venue',
      at: created + 2 * _dayMs,
    ));
  }
  if (status == BookingStatus.completed) {
    list.add(TimelineEntry(
      label: 'Match completed · Paid at venue',
      at: created + 2 * _dayMs + (1.5 * _hourMs).round(),
    ));
  }
  if (status == BookingStatus.noShow) {
    list.add(TimelineEntry(
      label: 'Marked as no-show',
      at: created + 2 * _dayMs,
    ));
  }
  return list;
}

Booking _mk(
  int t0,
  String id,
  String pitchId,
  int offset,
  String time,
  int duration,
  int price,
  String name,
  String phone,
  BookingStatus status, {
  BookingSource source = BookingSource.app,
  bool reviewed = false,
  VerificationMethod? verificationMethod,
}) {
  final daysBack = (-offset + 2) > 1 ? (-offset + 2) : 1;
  final created = t0 - daysBack * _dayMs + 3 * _hourMs;
  final method = verificationMethod ??
      ((status == BookingStatus.checkedIn || status == BookingStatus.completed)
          ? (source == BookingSource.walkIn
              ? VerificationMethod.manualOverride
              : VerificationMethod.qrPin)
          : (status == BookingStatus.noShow
              ? VerificationMethod.manualOverride
              : null));
  return Booking(
    id: id,
    code: 'PG-${jsPadStart(id.toUpperCase(), 6, '7K')}',
    pitchId: pitchId,
    date: dayKey(offset),
    time: time,
    duration: duration,
    price: price,
    customer: BookingCustomer(
      name: name,
      phone: phone,
      id: name == seedMe.name
          ? seedMe.id
          : name.toLowerCase().replaceAll(RegExp(r'\s+'), '-'),
    ),
    status: status,
    source: source,
    paymentCollected:
        status == BookingStatus.completed || status == BookingStatus.checkedIn,
    reviewed: reviewed,
    verificationMethod: method,
    timeline: _tl(status, created),
    createdAt: created,
  );
}

List<Booking> buildSeedBookings(int t0) => [
      // Player (Youssef) history
      _mk(t0, 'b1', 'p2', 2, '20:00', 60, 220, seedMe.name, seedMe.phone,
          BookingStatus.confirmed),
      _mk(t0, 'b2', 'p1', -5, '19:00', 90, 375, seedMe.name, seedMe.phone,
          BookingStatus.completed),
      _mk(t0, 'b3', 'p3', -18, '18:00', 90, 450, seedMe.name, seedMe.phone,
          BookingStatus.completed,
          reviewed: true),
      _mk(t0, 'b4', 'p4', -9, '21:00', 60, 260, seedMe.name, seedMe.phone,
          BookingStatus.cancelled),
      _mk(t0, 'b19', 'p1', 0, '22:00', 60, 250, seedMe.name, seedMe.phone,
          BookingStatus.confirmed),
      _mk(t0, 'b20', 'p1', -3, '20:00', 60, 250, seedMe.name, seedMe.phone,
          BookingStatus.noShow),
      _mk(t0, 'b21', 'p2', -12, '19:00', 60, 220, seedMe.name, seedMe.phone,
          BookingStatus.completed,
          reviewed: true),
      _mk(t0, 'b22', 'p4', -22, '20:00', 60, 260, seedMe.name, seedMe.phone,
          BookingStatus.completed,
          reviewed: true),
      _mk(t0, 'b23', 'p5', -29, '19:00', 90, 420, seedMe.name, seedMe.phone,
          BookingStatus.completed,
          reviewed: true),
      // Atlas Sports Group venue activity (owner + staff)
      _mk(t0, 'b5', 'p1', 0, '18:00', 60, 200, 'Amine Zahra',
          '+212 6 62 81 90 14', BookingStatus.confirmed),
      _mk(t0, 'b6', 'p1', 0, '19:00', 60, 250, 'Mehdi Lahlou',
          '+212 6 55 43 21 09', BookingStatus.checkedIn),
      _mk(t0, 'b7', 'p1', 0, '21:00', 60, 250, 'Hamza Naciri',
          '+212 6 61 77 30 42', BookingStatus.pending),
      _mk(t0, 'b8', 'p5', 0, '20:00', 90, 420, 'FC Maarif',
          '+212 6 70 22 18 65', BookingStatus.confirmed,
          source: BookingSource.walkIn),
      _mk(t0, 'b9', 'p5', 1, '19:00', 60, 280, 'Omar Tazi',
          '+212 6 58 90 11 27', BookingStatus.pending),
      _mk(t0, 'b10', 'p1', 1, '20:00', 60, 250, 'Karim Bennani',
          '+212 6 63 14 55 80', BookingStatus.confirmed),
      _mk(t0, 'b11', 'p5', 0, '17:00', 60, 240, 'Ilyas Chraibi',
          '+212 6 69 40 82 33', BookingStatus.completed),
      _mk(t0, 'b12', 'p1', -1, '20:00', 60, 250, 'Amine Zahra',
          '+212 6 62 81 90 14', BookingStatus.completed),
      _mk(t0, 'b13', 'p1', -1, '21:00', 60, 250, 'Rachid Alami',
          '+212 6 64 72 19 50', BookingStatus.noShow),
      _mk(t0, 'b14', 'p5', -2, '19:00', 90, 420, 'Hamza Naciri',
          '+212 6 61 77 30 42', BookingStatus.completed),
      _mk(t0, 'b15', 'p1', 2, '22:00', 60, 250, 'Anas Berrada',
          '+212 6 57 33 48 16', BookingStatus.pending),
      // Other venues (admin monitoring)
      _mk(t0, 'b16', 'p4', 0, '20:00', 60, 260, 'Soufiane Haddad',
          '+212 6 60 18 29 74', BookingStatus.confirmed),
      _mk(t0, 'b17', 'p3', 1, '18:00', 90, 450, 'Wydad Veterans',
          '+212 6 66 91 02 38', BookingStatus.confirmed),
      _mk(t0, 'b18', 'p6', 0, '21:00', 60, 180, 'Zakaria Amrani',
          '+212 6 52 47 63 91', BookingStatus.rejected),
      _mk(t0, 'b24', 'p4', -2, '21:00', 60, 260, 'Soufiane Haddad',
          '+212 6 60 18 29 74', BookingStatus.noShow),
    ];

List<AttendanceDispute> buildSeedDisputes(int t0) => [
      AttendanceDispute(
        id: 'd1',
        code: 'DSP-1038',
        tenantId: 't1',
        bookingId: 'b13',
        playerId: 'rachid-alami',
        playerName: 'Rachid Alami',
        reason:
            'Front desk was busy registering a walk-in when our team arrived at 20:55; we played on the pitch as scheduled.',
        status: DisputeStatus.open,
        createdAt: t0 - 14 * _hourMs,
      ),
      AttendanceDispute(
        id: 'd2',
        code: 'DSP-1042',
        tenantId: 't4',
        bookingId: 'b24',
        playerId: 'soufiane-haddad',
        playerName: 'Soufiane Haddad',
        reason:
            'Main gate on Route de Malabata was closed due to roadwork; staff redirected us 20 minutes late.',
        status: DisputeStatus.open,
        createdAt: t0 - 28 * _hourMs,
      ),
    ];

List<Review> buildSeedReviews(int t0) => [
      Review(
        id: 'r1',
        pitchId: 'p1',
        author: 'Hamza Naciri',
        rating: 5,
        text:
            'Best 5v5 pitch in Casablanca. The turf feels brand new and the lighting is perfect for evening games.',
        at: t0 - 2 * _dayMs,
        scores: const {'quality': 5, 'lighting': 5, 'cleanliness': 5, 'staff': 5},
        reply: 'Thank you Hamza — see you next week!',
      ),
      Review(
        id: 'r2',
        pitchId: 'p1',
        author: 'Salma Ait Lahcen',
        rating: 5,
        text:
            'Booked for a company match. Everything was on time and the staff had bibs and balls ready.',
        at: t0 - 6 * _dayMs,
        scores: const {'quality': 5, 'lighting': 4, 'cleanliness': 5, 'staff': 5},
      ),
      Review(
        id: 'r3',
        pitchId: 'p1',
        author: 'Mehdi Lahlou',
        rating: 4,
        text:
            'Great pitch, parking can be tight on Friday nights. Showers were clean.',
        at: t0 - 11 * _dayMs,
        scores: const {'quality': 5, 'lighting': 4, 'cleanliness': 4, 'staff': 4},
      ),
      Review(
        id: 'r4',
        pitchId: 'p5',
        author: 'Omar Tazi',
        rating: 4,
        text:
            'Good size for 7v7, a few worn patches near the goals but overall solid.',
        at: t0 - 3 * _dayMs,
      ),
      Review(
        id: 'r5',
        pitchId: 'p5',
        author: 'Rachid Alami',
        rating: 3,
        text: 'Changing rooms need some work. Pitch itself is fine.',
        at: t0 - 8 * _dayMs,
        flagged: false,
      ),
      Review(
        id: 'r6',
        pitchId: 'p2',
        author: 'Yassine Kettani',
        rating: 5,
        text:
            'Indoor, air-conditioned, and the café is a great bonus. Highly recommend in summer.',
        at: t0 - 4 * _dayMs,
      ),
      Review(
        id: 'r7',
        pitchId: 'p3',
        author: 'Youssef Benali',
        rating: 5,
        text: 'Unreal experience playing 11v11 on natural grass in Marrakech.',
        at: t0 - 16 * _dayMs,
      ),
      Review(
        id: 'r8',
        pitchId: 'p4',
        author: 'Nadia Fassi',
        rating: 5,
        text: 'The sea view at sunset is something else. Great surface too.',
        at: t0 - 5 * _dayMs,
      ),
      Review(
        id: 'r9',
        pitchId: 'p6',
        author: 'Anonymous',
        rating: 1,
        text: 'Spam link — cheap boots at www.example-shop.biz',
        at: t0 - 1 * _dayMs,
        flagged: true,
      ),
    ];

List<Notice> buildSeedNotices(int t0) => [
      Notice(
        id: 'n1',
        audience: NoticeAudience.player,
        type: NoticeType.confirmed,
        title: 'Booking confirmed',
        body:
            'City Soccer Arena confirmed your match on ${fmtDate(dayKey(2))} at 20:00.',
        at: t0 - 3 * _hourMs,
        read: false,
        bookingId: 'b1',
      ),
      Notice(
        id: 'n2',
        audience: NoticeAudience.player,
        type: NoticeType.review,
        title: 'How was Atlas Football?',
        body: 'Rate your last match and earn the Reviewer badge.',
        at: t0 - 20 * _hourMs,
        read: false,
        bookingId: 'b2',
      ),
      Notice(
        id: 'n3',
        audience: NoticeAudience.player,
        type: NoticeType.announcement,
        title: 'Now live in Tetouan',
        body: 'SIR TL3B is now available in Tetouan with 6 new pitches.',
        at: t0 - 2 * _dayMs,
        read: true,
      ),
      Notice(
        id: 'n4',
        audience: NoticeAudience.player,
        type: NoticeType.cancelled,
        title: 'Booking cancelled',
        body:
            'Your booking at Tangier Sports Club was cancelled. No fees applied.',
        at: t0 - 9 * _dayMs,
        read: true,
        bookingId: 'b4',
      ),
      Notice(
        id: 'n5',
        audience: NoticeAudience.owner,
        type: NoticeType.request,
        title: 'New booking request',
        body: 'Hamza Naciri requested Atlas Football today at 21:00.',
        at: t0 - 14 * 60000,
        read: false,
        bookingId: 'b7',
      ),
      Notice(
        id: 'n6',
        audience: NoticeAudience.owner,
        type: NoticeType.request,
        body: 'Omar Tazi requested Green Field 7v7 tomorrow at 19:00.',
        title: 'New booking request',
        at: t0 - 50 * 60000,
        read: false,
        bookingId: 'b9',
      ),
      Notice(
        id: 'n7',
        audience: NoticeAudience.owner,
        type: NoticeType.review,
        title: 'New 5-star review',
        body: 'Hamza Naciri: “Best 5v5 pitch in Casablanca.”',
        at: t0 - 2 * _dayMs,
        read: true,
      ),
      Notice(
        id: 'n8',
        audience: NoticeAudience.owner,
        type: NoticeType.announcement,
        title: 'Your invoice is ready',
        body: 'Pro plan — 199 DH. Renews on the 1st.',
        at: t0 - 4 * _dayMs,
        read: true,
      ),
      Notice(
        id: 'n9',
        audience: NoticeAudience.staff,
        type: NoticeType.checkin,
        title: 'Shift started',
        body: 'You are on shift at Atlas Football until 00:00.',
        at: t0 - 2 * _hourMs,
        read: true,
      ),
    ];

const Map<PermKey, bool> _fullPerms = {
  PermKey.bookings: true,
  PermKey.requests: true,
  PermKey.walkins: true,
  PermKey.checkin: true,
  PermKey.revenue: false,
  PermKey.settings: false,
};

List<StaffMember> buildSeedStaff() => [
      StaffMember(
        id: 's1',
        name: 'Salma Idrissi',
        phone: '+212 6 61 90 33 12',
        role: StaffRole.manager,
        status: StaffStatus.active,
        permissions: {..._fullPerms, PermKey.revenue: true},
      ),
      StaffMember(
        id: 's2',
        name: 'Reda Amrani',
        phone: '+212 6 68 24 71 05',
        role: StaffRole.receptionist,
        status: StaffStatus.active,
        permissions: Map<PermKey, bool>.from(_fullPerms),
      ),
      const StaffMember(
        id: 's3',
        name: 'Nabil Ouazzani',
        phone: '+212 6 50 87 62 44',
        role: StaffRole.groundskeeper,
        status: StaffStatus.inactive,
        permissions: {
          PermKey.bookings: true,
          PermKey.requests: false,
          PermKey.walkins: false,
          PermKey.checkin: true,
          PermKey.revenue: false,
          PermKey.settings: false,
        },
      ),
    ];

const List<Tenant> seedTenants = [
  Tenant(
    id: 't1',
    name: 'Atlas Sports Group',
    owner: 'Youssef Benali',
    email: 'youssef@atlas-sports.ma',
    phone: '+212 6 61 23 45 78',
    city: 'Casablanca',
    plan: PlanId.pro,
    pitches: 2,
    bookings: 1248,
    registered: '2024-09-14',
    status: TenantStatus.active,
  ),
  Tenant(
    id: 't2',
    name: 'City Soccer Arena',
    owner: 'Yassine Kettani',
    email: 'contact@citysoccer.ma',
    phone: '+212 6 62 10 45 89',
    city: 'Rabat',
    plan: PlanId.business,
    pitches: 4,
    bookings: 2310,
    registered: '2024-07-02',
    status: TenantStatus.active,
  ),
  Tenant(
    id: 't3',
    name: 'Champions Arena',
    owner: 'Leila Mansouri',
    email: 'leila@championsarena.ma',
    phone: '+212 6 77 31 08 52',
    city: 'Marrakech',
    plan: PlanId.business,
    pitches: 3,
    bookings: 1876,
    registered: '2024-08-21',
    status: TenantStatus.active,
  ),
  Tenant(
    id: 't4',
    name: 'Tangier Sports Club',
    owner: 'Karim El Khatib',
    email: 'karim@tsc.ma',
    phone: '+212 6 65 49 20 17',
    city: 'Tangier',
    plan: PlanId.pro,
    pitches: 2,
    bookings: 964,
    registered: '2024-11-05',
    status: TenantStatus.active,
  ),
  Tenant(
    id: 't5',
    name: 'Tetouan Five',
    owner: 'Hicham Bakkali',
    email: 'hicham@tetouanfive.ma',
    phone: '+212 6 53 82 14 66',
    city: 'Tetouan',
    plan: PlanId.starter,
    pitches: 1,
    bookings: 312,
    registered: '2025-02-11',
    status: TenantStatus.trial,
  ),
  Tenant(
    id: 't6',
    name: 'Océan Foot Center',
    owner: 'Mehdi Alaoui',
    email: 'mehdi@oceanfoot.ma',
    phone: '+212 6 70 12 34 56',
    city: 'Rabat',
    plan: PlanId.pro,
    pitches: 1,
    bookings: 0,
    registered: '2025-05-01',
    status: TenantStatus.trial,
  ),
  Tenant(
    id: 't7',
    name: 'Casa Five Club',
    owner: 'Ayoub Sqalli',
    email: 'ayoub@casafive.ma',
    phone: '+212 6 69 55 70 31',
    city: 'Casablanca',
    plan: PlanId.starter,
    pitches: 1,
    bookings: 145,
    registered: '2025-01-19',
    status: TenantStatus.suspended,
  ),
  Tenant(
    id: 't8',
    name: 'Marrakech Goals',
    owner: 'Imane Ziani',
    email: 'imane@mkgoals.ma',
    phone: '+212 6 60 93 47 25',
    city: 'Marrakech',
    plan: PlanId.pro,
    pitches: 2,
    bookings: 708,
    registered: '2024-12-03',
    status: TenantStatus.active,
  ),
];

List<ExtraCustomer> buildExtraCustomers() => [
      ExtraCustomer(
        name: 'Yassine Kettani',
        phone: '+212 6 62 10 45 89',
        visits: 6,
        last: dayKey(-12),
      ),
      ExtraCustomer(
        name: 'Salma Ait Lahcen',
        phone: '+212 6 71 28 64 93',
        visits: 4,
        last: dayKey(-6),
      ),
    ];
