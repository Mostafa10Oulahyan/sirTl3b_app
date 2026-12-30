import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import '../../state/app_store.dart';

/// Lightweight EN / FR / AR localization dictionary synced with `public.profiles.locale`.
class AppL10n {
  const AppL10n(this.code);

  final String code;

  bool get isRtl => code == 'ar';

  static String normalize(String? raw) {
    final v = (raw ?? 'en').trim().toLowerCase();
    if (v == 'fr' || v.startsWith('français') || v.startsWith('french')) {
      return 'fr';
    }
    if (v == 'ar' || v.startsWith('العربية') || v.startsWith('arabic')) {
      return 'ar';
    }
    return 'en';
  }

  static String labelFor(String code) => switch (normalize(code)) {
        'fr' => 'Français',
        'ar' => 'العربية',
        _ => 'English',
      };

  static AppL10n read(BuildContext context) {
    return AppL10n(context.read<AppStore>().localeCode);
  }

  static AppL10n of(BuildContext context, {bool listen = true}) {
    if (!listen) {
      return AppL10n(context.read<AppStore>().localeCode);
    }
    try {
      final code = context.select<AppStore, String>((s) => s.localeCode);
      return AppL10n(code);
    } catch (_) {
      // Safe fallback if invoked from a tap handler / dialog callback outside build().
      return AppL10n(context.read<AppStore>().localeCode);
    }
  }

  static String t(String code, String key) {
    final norm = normalize(code);
    return _strings[norm]?[key] ?? _strings['en']?[key] ?? key;
  }

  String call(String key) => t(code, key);

  static const Map<String, Map<String, String>> _strings = {
    'en': {
      // Player Bottom Tabs
      'nav.home': 'Home',
      'nav.explore': 'Explore',
      'nav.bookings': 'Bookings',
      'nav.saved': 'Saved',
      'nav.profile': 'Profile',
      // Owner / Staff Bottom Tabs
      'nav.calendar': 'Calendar',
      'nav.requests': 'Requests',
      'nav.pitches': 'Pitches',
      'nav.more': 'More',
      'nav.today': 'Today',
      'nav.walkin': 'Walk-in',
      'nav.activity': 'Activity',
      // Home
      'home.good_morning': 'Good morning,',
      'home.good_afternoon': 'Good afternoon,',
      'home.good_evening': 'Good evening,',
      'home.ready_prefix': ', ready for\nyour next ',
      'home.match_word': 'match?',
      'home.search_hint': 'Search pitches, areas…',
      'home.next_match': 'Your next match',
      'home.no_upcoming': 'No upcoming matches',
      'home.book_week': 'Book a pitch for this week.',
      'home.book': 'Book',
      'home.featured_pitches': 'Featured pitches',
      'home.see_all': 'See all',
      'home.own_pitch': 'Own a football pitch?',
      'home.own_pitch_sub': 'Switch to your Owner workspace — same account.',
      'home.nearby_in': 'Nearby in',
      'home.nearby_pitches': 'Nearby pitches',
      'home.popular_locations': 'Popular locations',
      'home.all_bookings': 'All bookings',
      'home.tonight': 'Tonight',
      'home.under_200': 'Under 200 DH',
      'home.top_rated': 'Top rated',
      'home.map': 'Map',
      'home.details': 'Details',
      // Explore / Bookings / Saved
      'explore.title': 'Explore',
      'explore.search_placeholder': 'Pitch, area or city',
      'bookings.eyebrow': 'Your matches',
      'bookings.title': 'Bookings',
      'bookings.all': 'All',
      'bookings.upcoming': 'Upcoming',
      'bookings.pending': 'Pending',
      'bookings.confirmed': 'Confirmed',
      'bookings.checkedIn': 'Checked in',
      'bookings.completed': 'Completed',
      'bookings.cancelled': 'Cancelled',
      'bookings.rejected': 'Declined',
      'bookings.noShow': 'No-show',
      'bookings.expired': 'Expired',
      'saved.eyebrow': 'Favorites',
      'saved.title': 'Saved pitches',
      // Owner
      'owner.today_glance': 'Today at a glance',
      'owner.revenue_today': 'Today’s revenue',
      'owner.bookings_today': 'Bookings today',
      'owner.pending_requests': 'Pending requests',
      'owner.free_slots': 'Free slots today',
      'owner.todays_matches': 'Today’s matches',
      'owner.revenue_overview': 'Revenue overview',
      'owner.recent_activity': 'Recent activity',
      'owner.business': 'Business',
      'owner.account': 'Account',
      'owner.pricing': 'Pricing',
      'owner.opening_hours': 'Opening hours',
      'owner.reviews': 'Reviews',
      'owner.customers': 'Customers',
      'owner.staff_roles': 'Staff & roles',
      'owner.call_settings': 'Call settings',
      'owner.analytics': 'Revenue & analytics',
      'owner.subscription': 'Subscription & billing',
      'owner.business_settings': 'Business settings',
      'owner.switch_workspace': 'Switch venue workspace',
      'owner.open_staff': 'Open Staff app',
      'owner.switch_player': 'Switch to Player workspace',
      // Profile
      'profile.bookings': 'Bookings',
      'profile.games_played': 'Games played',
      'profile.reviews': 'Reviews',
      'profile.edit': 'Edit profile',
      'profile.spaces': 'Tenant & Staff Spaces',
      'profile.spaces_sub_empty':
          'Create a Pitch Owner workspace or join as venue staff',
      'profile.notifications': 'Notifications',
      'profile.settings': 'Settings',
      'profile.help': 'Help & support',
      'profile.sign_out': 'Sign out',
      // Settings
      'settings.title': 'Settings',
      'settings.account': 'Account',
      'settings.personal_info': 'Personal information',
      'settings.change_password': 'Change password',
      'settings.preferences': 'Preferences',
      'settings.language': 'Language',
      'settings.notifications': 'Notifications',
      'settings.booking_updates': 'Booking updates',
      'settings.booking_updates_sub': 'Confirmations, changes, cancellations',
      'settings.match_reminders': 'Match reminders',
      'settings.match_reminders_sub': '2 hours before kick-off',
      'settings.offers_news': 'Offers & news',
      'settings.privacy': 'Privacy',
      'settings.public_profile': 'Public player profile',
      'settings.precise_location': 'Use precise location',
      'settings.account_mgmt': 'Account management',
      'settings.download_data': 'Download my data',
      'settings.delete_account': 'Delete account',
      'settings.lang_saved': 'Language saved',
      // Spaces Switcher
      'spaces.title': 'Spaces & Workspaces',
      'spaces.subtitle':
          'Switch between Player, Tenant (Pitch Owner), and Staff spaces authorized for your account.',
      'spaces.player': 'Player Space',
      'spaces.player_sub':
          'Discover pitches, book slots & manage your matches',
      'spaces.yours': 'YOUR TENANT & STAFF SPACES',
      'spaces.tenant_btn': 'Tenant Space',
      'spaces.staff_btn': 'Staff Space',
      'spaces.create_or_join': 'CREATE OR JOIN A SPACE',
      'spaces.create_tenant': 'Create Tenant Space',
      'spaces.create_tenant_sub':
          'Register your venue, list pitches & manage bookings',
      'spaces.join_staff': 'Join Staff Space',
      'spaces.join_staff_sub':
          'Enter a venue invitation code to join as staff',
      'spaces.super_admin': 'Super Admin',
      'spaces.super_admin_sub': 'Verified platform control center',
    },
    'fr': {
      // Player Bottom Tabs
      'nav.home': 'Accueil',
      'nav.explore': 'Explorer',
      'nav.bookings': 'Réservations',
      'nav.saved': 'Favoris',
      'nav.profile': 'Profil',
      // Owner / Staff Bottom Tabs
      'nav.calendar': 'Agenda',
      'nav.requests': 'Demandes',
      'nav.pitches': 'Terrains',
      'nav.more': 'Plus',
      'nav.today': 'Aujourd’hui',
      'nav.walkin': 'Sur place',
      'nav.activity': 'Activité',
      // Home
      'home.good_morning': 'Bonjour,',
      'home.good_afternoon': 'Bon après-midi,',
      'home.good_evening': 'Bonsoir,',
      'home.ready_prefix': ', prêt pour\nvotre prochain ',
      'home.match_word': 'match ?',
      'home.search_hint': 'Rechercher terrains, quartiers…',
      'home.next_match': 'Votre prochain match',
      'home.no_upcoming': 'Aucun match prévu',
      'home.book_week': 'Réservez un terrain pour cette semaine.',
      'home.book': 'Réserver',
      'home.featured_pitches': 'Terrains à la une',
      'home.see_all': 'Tout voir',
      'home.own_pitch': 'Vous possédez un terrain ?',
      'home.own_pitch_sub':
          'Basculez vers votre espace Propriétaire — même compte.',
      'home.nearby_in': 'À proximité à',
      'home.nearby_pitches': 'Terrains à proximité',
      'home.popular_locations': 'Villes populaires',
      'home.all_bookings': 'Toutes les réservations',
      'home.tonight': 'Ce soir',
      'home.under_200': 'Moins de 200 DH',
      'home.top_rated': 'Mieux notés',
      'home.map': 'Carte',
      'home.details': 'Détails',
      // Explore / Bookings / Saved
      'explore.title': 'Explorer',
      'explore.search_placeholder': 'Terrain, quartier ou ville',
      'bookings.eyebrow': 'Vos matchs',
      'bookings.title': 'Réservations',
      'bookings.all': 'Toutes',
      'bookings.upcoming': 'À venir',
      'bookings.pending': 'En attente',
      'bookings.confirmed': 'Confirmées',
      'bookings.checkedIn': 'Enregistrées',
      'bookings.completed': 'Terminées',
      'bookings.cancelled': 'Annulées',
      'bookings.rejected': 'Refusées',
      'bookings.noShow': 'Absence',
      'bookings.expired': 'Expirées',
      'saved.eyebrow': 'Favoris',
      'saved.title': 'Terrains favoris',
      // Owner
      'owner.today_glance': 'Aperçu du jour',
      'owner.revenue_today': 'Revenus du jour',
      'owner.bookings_today': 'Réservations du jour',
      'owner.pending_requests': 'Demandes en attente',
      'owner.free_slots': 'Créneaux libres',
      'owner.todays_matches': 'Matchs du jour',
      'owner.revenue_overview': 'Aperçu des revenus',
      'owner.recent_activity': 'Activité récente',
      'owner.business': 'Complexe',
      'owner.account': 'Compte',
      'owner.pricing': 'Tarifs',
      'owner.opening_hours': 'Horaires d’ouverture',
      'owner.reviews': 'Avis',
      'owner.customers': 'Clients',
      'owner.staff_roles': 'Équipe & rôles',
      'owner.call_settings': 'Paramètres d’appel',
      'owner.analytics': 'Revenus & statistiques',
      'owner.subscription': 'Abonnement & facturation',
      'owner.business_settings': 'Paramètres du complexe',
      'owner.switch_workspace': 'Changer de complexe',
      'owner.open_staff': 'Ouvrir l’espace Staff',
      'owner.switch_player': 'Passer à l’espace Joueur',
      // Profile
      'profile.bookings': 'Réservations',
      'profile.games_played': 'Matchs joués',
      'profile.reviews': 'Avis',
      'profile.edit': 'Modifier le profil',
      'profile.spaces': 'Espaces Propriétaire & Staff',
      'profile.spaces_sub_empty':
          'Créez un espace Propriétaire ou rejoignez une équipe',
      'profile.notifications': 'Notifications',
      'profile.settings': 'Paramètres',
      'profile.help': 'Aide & support',
      'profile.sign_out': 'Se déconnecter',
      // Settings
      'settings.title': 'Paramètres',
      'settings.account': 'Compte',
      'settings.personal_info': 'Informations personnelles',
      'settings.change_password': 'Changer le mot de passe',
      'settings.preferences': 'Préférences',
      'settings.language': 'Langue',
      'settings.notifications': 'Notifications',
      'settings.booking_updates': 'Mises à jour des réservations',
      'settings.booking_updates_sub': 'Confirmations, modifications, annulations',
      'settings.match_reminders': 'Rappels de match',
      'settings.match_reminders_sub': '2 heures avant le coup d’envoi',
      'settings.offers_news': 'Offres & actualités',
      'settings.privacy': 'Confidentialité',
      'settings.public_profile': 'Profil joueur public',
      'settings.precise_location': 'Utiliser la position précise',
      'settings.account_mgmt': 'Gestion du compte',
      'settings.download_data': 'Télécharger mes données',
      'settings.delete_account': 'Supprimer le compte',
      'settings.lang_saved': 'Langue enregistrée',
      // Spaces Switcher
      'spaces.title': 'Espaces & Workspaces',
      'spaces.subtitle':
          'Basculez entre vos espaces Joueur, Propriétaire et Staff autorisés.',
      'spaces.player': 'Espace Joueur',
      'spaces.player_sub':
          'Découvrez des terrains, réservez et gérez vos matchs',
      'spaces.yours': 'VOS ESPACES PROPRIÉTAIRE & STAFF',
      'spaces.tenant_btn': 'Espace Propriétaire',
      'spaces.staff_btn': 'Espace Staff',
      'spaces.create_or_join': 'CRÉER OU REJOINDRE UN ESPACE',
      'spaces.create_tenant': 'Créer un espace Propriétaire',
      'spaces.create_tenant_sub':
          'Enregistrez votre complexe, publiez vos terrains et gérez les réservations',
      'spaces.join_staff': 'Rejoindre un espace Staff',
      'spaces.join_staff_sub':
          'Entrez le code d’invitation pour rejoindre une équipe',
      'spaces.super_admin': 'Super Admin',
      'spaces.super_admin_sub': 'Centre de contrôle vérifié de la plateforme',
    },
    'ar': {
      // Player Bottom Tabs
      'nav.home': 'الرئيسية',
      'nav.explore': 'استكشف',
      'nav.bookings': 'حجوزاتي',
      'nav.saved': 'المفضلة',
      'nav.profile': 'حسابي',
      // Owner / Staff Bottom Tabs
      'nav.calendar': 'التقويم',
      'nav.requests': 'الطلبات',
      'nav.pitches': 'الملاعب',
      'nav.more': 'المزيد',
      'nav.today': 'اليوم',
      'nav.walkin': 'حجز مباشر',
      'nav.activity': 'النشاط',
      // Home
      'home.good_morning': 'صباح الخير،',
      'home.good_afternoon': 'مساء الخير،',
      'home.good_evening': 'مساء النور،',
      'home.ready_prefix': '، جاهز\nلمباراتك القادمة ',
      'home.match_word': '؟',
      'home.search_hint': 'ابحث عن ملاعب أو أحياء…',
      'home.next_match': 'مباراتك القادمة',
      'home.no_upcoming': 'لا توجد مباريات قادمة',
      'home.book_week': 'احجز ملعباً لهذا الأسبوع.',
      'home.book': 'احجز',
      'home.featured_pitches': 'ملاعب مميزة',
      'home.see_all': 'عرض الكل',
      'home.own_pitch': 'هل تمتلك ملعب كرة قدم؟',
      'home.own_pitch_sub': 'انتقل إلى فضاء المالك بنفس الحساب.',
      'home.nearby_in': 'قريب منك في',
      'home.nearby_pitches': 'ملاعب قريبة',
      'home.popular_locations': 'المدن الشائعة',
      'home.all_bookings': 'كل الحجوزات',
      'home.tonight': 'الليلة',
      'home.under_200': 'أقل من 200 درهم',
      'home.top_rated': 'الأعلى تقييماً',
      'home.map': 'الخريطة',
      'home.details': 'التفاصيل',
      // Explore / Bookings / Saved
      'explore.title': 'استكشف',
      'explore.search_placeholder': 'ملعب، حي أو مدينة',
      'bookings.eyebrow': 'مبارياتك',
      'bookings.title': 'الحجوزات',
      'bookings.all': 'الكل',
      'bookings.upcoming': 'القادمة',
      'bookings.pending': 'قيد الانتظار',
      'bookings.confirmed': 'مؤكدة',
      'bookings.checkedIn': 'تم الحضور',
      'bookings.completed': 'المكتملة',
      'bookings.cancelled': 'الملغاة',
      'bookings.rejected': 'مرفوضة',
      'bookings.noShow': 'غياب',
      'bookings.expired': 'منتهية',
      'saved.eyebrow': 'المفضلة',
      'saved.title': 'الملاعب المحفوظة',
      // Owner
      'owner.today_glance': 'نظرة سريعة على اليوم',
      'owner.revenue_today': 'مداخيل اليوم',
      'owner.bookings_today': 'حجوزات اليوم',
      'owner.pending_requests': 'طلبات قيد الانتظار',
      'owner.free_slots': 'الأوقات المتاحة',
      'owner.todays_matches': 'مباريات اليوم',
      'owner.revenue_overview': 'ملخص المداخيل',
      'owner.recent_activity': 'النشاط الأخير',
      'owner.business': 'الملعب والعمل',
      'owner.account': 'الحساب',
      'owner.pricing': 'الأسعار',
      'owner.opening_hours': 'ساعات العمل',
      'owner.reviews': 'التقييمات',
      'owner.customers': 'العملاء',
      'owner.staff_roles': 'الطاقم والصلاحيات',
      'owner.call_settings': 'إعدادات المكالمات',
      'owner.analytics': 'المداخيل والإحصائيات',
      'owner.subscription': 'الاشتراك والفواتير',
      'owner.business_settings': 'إعدادات العمل',
      'owner.switch_workspace': 'تبديل فضاء الملعب',
      'owner.open_staff': 'فتح تطبيق الطاقم',
      'owner.switch_player': 'التبديل إلى فضاء اللاعب',
      // Profile
      'profile.bookings': 'الحجوزات',
      'profile.games_played': 'المباريات',
      'profile.reviews': 'التقييمات',
      'profile.edit': 'تعديل الملف الشخصي',
      'profile.spaces': 'فضاء المالك والطاقم',
      'profile.spaces_sub_empty': 'أنشئ فضاء مالك ملعب أو انضم كعضو في الطاقم',
      'profile.notifications': 'الإشعارات',
      'profile.settings': 'الإعدادات',
      'profile.help': 'المساعدة والدعم',
      'profile.sign_out': 'تسجيل الخروج',
      // Settings
      'settings.title': 'الإعدادات',
      'settings.account': 'الحساب',
      'settings.personal_info': 'المعلومات الشخصية',
      'settings.change_password': 'تغيير كلمة المرور',
      'settings.preferences': 'التفضيلات',
      'settings.language': 'اللغة',
      'settings.notifications': 'الإشعارات',
      'settings.booking_updates': 'تحديثات الحجوزات',
      'settings.booking_updates_sub': 'التأكيدات والتعديلات والإلغاءات',
      'settings.match_reminders': 'تذكير بالمباريات',
      'settings.match_reminders_sub': 'قبل ساعتين من موعد المباراة',
      'settings.offers_news': 'العروض والأخبار',
      'settings.privacy': 'الخصوصية',
      'settings.public_profile': 'ملف لاعب عام',
      'settings.precise_location': 'استخدام الموقع الدقيق',
      'settings.account_mgmt': 'إدارة الحساب',
      'settings.download_data': 'تحميل بياناتي',
      'settings.delete_account': 'حذف الحساب',
      'settings.lang_saved': 'تم حفظ اللغة',
      // Spaces Switcher
      'spaces.title': 'الفضاءات ومساحات العمل',
      'spaces.subtitle':
          'التنقل بين فضاء اللاعب وفضاء المالك وفضاء الطاقم المصرح بها لحسابك.',
      'spaces.player': 'فضاء اللاعب',
      'spaces.player_sub': 'اكتشف الملاعب، احجز الأوقات وأدر مبارياتك',
      'spaces.yours': 'فضاءات المالك والطاقم الخاصة بك',
      'spaces.tenant_btn': 'فضاء المالك',
      'spaces.staff_btn': 'فضاء الطاقم',
      'spaces.create_or_join': 'إنشاء أو الانضمام إلى فضاء',
      'spaces.create_tenant': 'إنشاء فضاء مالك ملعب',
      'spaces.create_tenant_sub': 'سجّل ملعبك وأدر الحجوزات والطاقم',
      'spaces.join_staff': 'الانضمام إلى فضاء الطاقم',
      'spaces.join_staff_sub': 'أدخل رمز الدعوة للانضمام كعضو في الطاقم',
      'spaces.super_admin': 'المدير العام',
      'spaces.super_admin_sub': 'مركز التحكم الموثق للمنصة',
    },
  };
}
