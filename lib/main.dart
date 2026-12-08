import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart' show AudioPlayer, DeviceFileSource;
import 'package:firebase_core/firebase_core.dart' show Firebase;
import 'package:firebase_messaging/firebase_messaging.dart' show AuthorizationStatus, FirebaseMessaging, RemoteMessage;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as fw show Text;
import 'package:flutter/services.dart' show Clipboard, ClipboardData, HapticFeedback, MethodChannel;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;
import 'package:nearby_connections/nearby_connections.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart' show AudioEncoder, AudioRecorder, RecordConfig;
import 'package:video_player/video_player.dart';
import 'package:cryptography/cryptography.dart'
    show AesGcm, Ed25519, Hkdf, Hmac, KeyPairType, Pbkdf2, SecretBox, SecretKey, Sha256, Signature, SimpleKeyPair, SimplePublicKey, X25519;

const svc = 'com.btchat.app';
const strat = Strategy.P2P_CLUSTER;
const seed = Color(0xFF2F6BFF);
const ownerPk = '4WViu8FM9l7q8f0JmoawykKzCyzcRWJSFooFcGf88I8=';
const storyColors = [
  Color(0xFF0E7C66),
  Color(0xFF6A1B9A),
  Color(0xFFC2185B),
  Color(0xFFEF6C00),
  Color(0xFF1565C0),
];

// خلفيات القصص النصية (تدرّجات) وخطوطها
const kStoryBgs = <List<Color>>[
  [Color(0xFF0E7C66), Color(0xFF14C8E8)],
  [Color(0xFF6A1B9A), Color(0xFFEC4899)],
  [Color(0xFFC2185B), Color(0xFFFF8A65)],
  [Color(0xFFEF6C00), Color(0xFFFFCA28)],
  [Color(0xFF1565C0), Color(0xFF7C3AED)],
  [Color(0xFF0B1022), Color(0xFF3B2FD6)],
  [Color(0xFF111111), Color(0xFF434343)],
  [Color(0xFF2E7D32), Color(0xFFA5D6A7)],
  [Color(0xFF880E4F), Color(0xFF311B92)],
  [Color(0xFFFFB300), Color(0xFFFF6F00)],
];

class StoryFont {
  final String label, family;
  final bool ar;
  const StoryFont(this.label, this.family, this.ar);
}

const kStoryFonts = <StoryFont>[
  StoryFont('Cairo', 'Cairo', true),
  StoryFont('Tajawal', 'Tajawal', true),
  StoryFont('Amiri', 'Amiri', true),
  StoryFont('Lalezar', 'Lalezar', true),
  StoryFont('Reem Kufi', 'Reem Kufi', true),
  StoryFont('Aref Ruqaa', 'Aref Ruqaa', true),
  StoryFont('Poppins', 'Poppins', false),
  StoryFont('Pacifico', 'Pacifico', false),
  StoryFont('Bebas Neue', 'Bebas Neue', false),
  StoryFont('Playfair', 'Playfair Display', false),
  StoryFont('Caveat', 'Caveat', false),
];

TextStyle storyTextStyle(int f, {double size = 28}) {
  final fo = kStoryFonts[f.clamp(0, kStoryFonts.length - 1)];
  return GoogleFonts.getFont(fo.family,
      textStyle: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w700, height: 1.3));
}

const accents = [
  Color(0xFF2F6BFF),
  Color(0xFF6A1B9A),
  Color(0xFFC2185B),
  Color(0xFFEF6C00),
  Color(0xFF1565C0),
  Color(0xFF455A64),
  // ألوان ORX Plus الحصرية (من kPlusFrom وطالع)
  Color(0xFFAB47BC),
  Color(0xFFFFB300),
  Color(0xFF00E676),
  Color(0xFFFF4081),
];
const kPlusFrom = 6;
// ألوان واجهة المحادثات (الوضع الداكن): كحلي مع لمسات سماوية وزرقاء وبنفسجية
const kNavyBg = Color(0xFF060C24);
const kNavyCard = Color(0xFF0E1736);
const kBubbleA = Color(0xFF3B4BF5);
const kBubbleB = Color(0xFF6A3DF0);
final accentIdx = ValueNotifier<int>(0);
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.dark);

const kAutoVerifyFollowers = 100; // عدد المتابعين للتوثيق التلقائي (غيّره بعدين)
const kContactEmail = 'orxchat.support@gmail.com';
final langCode = ValueNotifier<String>('ar');
bool get isEn => langCode.value == 'en';

const _en = <String, String>{
  'دردشة بدون إنترنت': 'Chat without internet',
  'مفيش اتصال بالإنترنت': 'No internet connection',
  'فحص الاتصال': 'Check connection',
  'إعادة المحاولة': 'Retry',
  'إغلاق': 'Close',
  'فعّل Anonymous sign-ins من إعدادات Supabase': 'Enable Anonymous sign-ins in the Supabase settings',
  'انتهت جلسة الإنترنت': 'Internet session expired',
  'الآن': 'Now',
  'مجموعة': 'Group',
  'اكتب اسمك، واسم مستخدم 3 حروف أو أكتر (إنجليزي/أرقام)': 'Enter your name and a username of 3+ characters (English letters/numbers)',
  'مفتاح المالك غلط': 'Wrong owner key',
  'الشخص ده لازم يتصل بيك الأول': 'This person must connect with you first',
  'الملف الشخصي': 'Profile',
  'إلغاء التوثيق': 'Remove verification',
  'توثيق الحساب': 'Verify account',
  'حذف الجهة': 'Delete contact',
  'تعديل الملف الشخصي': 'Edit profile',
  'أهلاً بيك في ORX': 'Welcome to ORX',
  'دردشة بدون إنترنت مع الناس القريبين منك': 'Chat without internet with people near you',
  'الاسم': 'Name',
  'اسم المستخدم': 'Username',
  'نبذة عنك': 'About you',
  'مفتاح المالك (للمالك فقط)': 'Owner key (owner only)',
  'حفظ': 'Save',
  'شغّل البلوتوث والموقع (GPS) وجرّب تاني': 'Turn on Bluetooth and location (GPS) and try again',
  'رفض': 'Decline',
  'قبول': 'Accept',
  'تعذر الاتصال': "Couldn't connect",
  'مفيش حد متصل من المحادثة دي دلوقتي': 'No one from this chat is connected right now',
  'اسم مجموعتك': 'Your group name',
  'إلغاء': 'Cancel',
  'إنشاء': 'Create',
  'أعضاء المجموعة': 'Group members',
  'اتصل بأشخاص الأول من "الأجهزة القريبة" وهيظهروا هنا': 'Connect with people first from "Nearby" and they will show up here',
  'قصة نصية': 'Text story',
  'قصة بصورة': 'Photo story',
  'نشر': 'Post',
  'إضافة': 'Add',
  'قصتي': 'My story',
  'متصل الآن': 'Online now',
  'المحادثات': 'Chats',
  'المنشورات': 'Posts',
  'القريبة': 'Nearby',
  'حسابي': 'Profile',
  'المظهر': 'Settings',
  'أصوات الإشعارات': 'Notification sounds',
  'دعوة صديق': "Invite a friend",
  'انسخ الرسالة وابعتها لأصحابك على أي تطبيق.': "Copy the message and send it to your friends on any app.",
  'نسخ الرسالة': "Copy message",
  'تم نسخ رسالة الدعوة': "Invite message copied",
  'مشاركة ملفي ودعوة الأصدقاء': "Share my profile and invite friends",
  'تخطّي': "Skip",
  'التالي': "Next",
  'ابدأ الآن': "Get started",
  'تواصل في أي وقت': "Stay connected, anytime",
  'رسائل مشفّرة مع أصدقائك بالإنترنت، وبالبلوتوث لما يكونوا قريبين منك.': "Encrypted messages with friends online, and over Bluetooth when they are nearby.",
  'مجتمعات واكتشاف': "Communities and discovery",
  'انضم لمجتمعات تهمّك، وشارك قصصك ومنشوراتك، وأعد نشر الأفضل بـ Relay.': "Join communities you care about, share stories and posts, and Relay the best ones.",
  'مساعدك الذكي يكتب معك، يحسّن رسائلك، ويلخّص النصوص.': "Your smart assistant writes with you, improves your messages and summarizes texts.",
  'خصوصيتك أولاً': "Your privacy comes first",
  'محادثاتك مشفّرة، وإنت اللي بتتحكم في حسابك وظهورك.': "Your chats are encrypted, and you control your account and visibility.",
  'تمت إعادة النشر لمتابعيك': "Relayed to your followers",
  'أعدت نشر هذا المنشور من قبل': "You already relayed this post",
  'تعذر إعادة النشر': "Couldn't relay",
  'تم إلغاء Relay': "Relay removed",
  'تعذر إلغاء Relay': "Couldn't remove Relay",
  'إلغاء Relay': "Undo Relay",
  'إعادة نشر المنشور لمتابعيك': "Share this post with your followers",
  'أضف تعليقك فوق المنشور': "Add your thoughts on top of the post",
  'اكتب رأيك فوق المنشور...': "Write your thoughts...",
  'Relay متاح للمنشورات المنشورة على الإنترنت فقط': "Relay is only available for online posts",
  'لا يمكنك عمل Relay لمنشورك': "You can't relay your own post",
  'منشورات الحسابات الخاصة لا يمكن إعادة نشرها': "Private account posts can't be relayed",
  'مساعدك الذكي للكتابة والتلخيص والأفكار': "Your smart assistant for writing, summaries and ideas",
  'ORX AI يحتاج اتصالاً بالإنترنت وحساباً مسجّلاً': "ORX AI needs an internet connection and a signed-in account",
  'اكتب منشوراً': "Write a post",
  'حسّن رسالتي': "Improve my message",
  'لخّص نصاً': "Summarize a text",
  'اقترح أفكاراً': "Suggest ideas",
  'اكتب لي منشوراً عن: ': "Write me a post about: ",
  'حسّن هذه الرسالة وصحّحها: ': "Improve and proofread this message: ",
  'لخّص لي هذا النص: ': "Summarize this text for me: ",
  'اقترح لي 5 أفكار لمحتوى أو مجتمعات عن: ': "Suggest 5 content or community ideas about: ",
  'مرحباً، أنا ORX AI': "Hi, I am ORX AI",
  'أكتب معك، أحسّن رسائلك، ألخّص، وأقترح أفكاراً. اسألني أي شيء.': "I write with you, improve your messages, summarize and suggest ideas. Ask me anything.",
  'المحادثات السابقة': "Previous chats",
  'محادثة جديدة': "New chat",
  'لا توجد محادثات سابقة': "No previous chats",
  'تعذر تحميل المحادثة': "Couldn't load the chat",
  'تعذر تحميل المحادثات السابقة': "Couldn't load previous chats",
  'اكتب رسالتك لـ ORX AI...': "Message ORX AI...",
  'ORX AI يكتب...': "ORX AI is typing...",
  'لا يوجد اتصال بالإنترنت. تأكد من الشبكة وحاول مرة أخرى.': "No internet connection. Check your network and try again.",
  'انتهت مهلة الطلب. حاول مرة أخرى.': "The request timed out. Try again.",
  'وصلت للحد اليومي لاستخدام ORX AI. جرّب غداً.': "You've reached today's ORX AI limit. Try again tomorrow.",
  'طلبات كثيرة في وقت قصير. انتظر قليلاً وحاول مرة أخرى.': "Too many requests in a short time. Wait a moment and try again.",
  'ORX AI غير مُفعّل بعد من جهة الخادم.': "ORX AI is not enabled on the server yet.",
  'الرسالة طويلة جداً. اختصرها وحاول مرة أخرى.': "The message is too long. Shorten it and try again.",
  'المحادثة غير موجودة. ابدأ محادثة جديدة.': "Chat not found. Start a new chat.",
  'انتهت جلستك. أعد تسجيل الدخول.': "Your session expired. Sign in again.",
  'خدمة ORX AI غير منشورة على الخادم بعد.': "The ORX AI service is not deployed on the server yet.",
  'المساعد مشغول الآن. حاول بعد لحظات.': "The assistant is busy. Try again in a moment.",
  'تعذر الحصول على رد الآن. حاول مرة أخرى.': "Couldn't get a reply right now. Try again.",
  'اكتب شيئاً...': "Write something...",
  'استرجاع المحادثات': "Restore chats",
  'جارٍ استرجاع المحادثات...': "Restoring chats...",
  'تعذر الاتصال، جرّب لاحقاً': "Couldn't connect, try later",
  'لا توجد رسائل جديدة للاسترجاع': "No new messages to restore",
  'شكل الستوري': 'Story ring style',
  'كلاسيك': 'Classic',
  'نيون': 'Neon',
  'ذهبي': 'Gold',
  'مقطّع': 'Dashed',
  'صانع محتوى': 'Creator',
  'نشاط تجاري': 'Business',
  'فن وتصميم': 'Art & design',
  'تعليم': 'Education',
  'تخصص الحساب': 'Account type',
  'حساب شخصي': 'Personal account',
  'حساب احترافي': 'Professional account',
  'التحويل إلى حساب احترافي': 'Switch to a professional account',
  'تغيير': 'Change',
  'اختر تخصص صفحتك لتظهر للناس وتشوف إحصائيات المشاهدات والزيارات.': 'Pick your page type to show it to people and see views and visits stats.',
  'مشاهدات المحتوى': 'Content views',
  'زيارات الملف (30 يوم)': 'Profile visits (30 days)',
  'زوار مختلفون (30 يوم)': 'Unique visitors (30 days)',
  'تم تحويل حسابك إلى حساب احترافي': 'Your account is now professional',
  'رجع حسابك شخصي': 'Your account is personal again',
  'تعذر تغيير التخصص': "Couldn't change the account type",
  'إشعارات المتابعات هتظهر هنا': 'Follow notifications will show up here',
  'أمس': 'Yesterday',
  'الإثنين': 'Mon',
  'الثلاثاء': 'Tue',
  'الأربعاء': 'Wed',
  'الخميس': 'Thu',
  'الجمعة': 'Fri',
  'السبت': 'Sat',
  'الأحد': 'Sun',
  'إيموجي': 'Emoji',
  'إرفاق صورة': 'Attach image',
  'المجتمعات': 'Communities',
  'مجتمعاتي': 'My communities',
  'إنشاء مجتمع': 'Create community',
  'اهتماماتي': 'My interests',
  'ابحث عن مجتمع أو اهتمام': 'Search communities or interests',
  'الكل': 'All',
  'مقترحة لك': 'Suggested for you',
  'عضو': 'members',
  'انضمام': 'Join',
  'طلب انضمام': 'Request to join',
  'بانتظار الموافقة': 'Pending approval',
  'بانتظار موافقة المشرف': 'Waiting for moderator approval',
  'تعذر التحميل': 'Couldn\'t load',
  'لم تنضم لأي مجتمع بعد': 'You haven\'t joined any community yet',
  'لا توجد مجتمعات مطابقة': 'No matching communities',
  'انضممت للمجتمع': 'You joined the community',
  'تم إرسال طلب الانضمام': 'Join request sent',
  'اسم المجتمع': 'Community name',
  'الوصف': 'Description',
  'الفئة': 'Category',
  'الاهتمامات (حتى 5)': 'Interests (up to 5)',
  'مجتمع خاص': 'Private community',
  'الانضمام بموافقتك، والمنشورات للأعضاء فقط': 'Joining needs your approval; posts are for members only',
  'قواعد المجتمع (اختياري)': 'Community rules (optional)',
  'قواعد المجتمع': 'Community rules',
  'اسم المجتمع من 3 إلى 40 حرفاً': 'Community name must be 3 to 40 characters',
  'اختر اهتماماً واحداً على الأقل': 'Pick at least one interest',
  'الحد الأقصى 5 اهتمامات': 'Maximum 5 interests',
  'تعذر رفع الصورة': 'Couldn\'t upload the image',
  'اختر من 3 إلى 5 اهتمامات': 'Pick 3 to 5 interests',
  'نستخدمها لاقتراح مجتمعات تناسبك.': 'We use them to suggest communities for you.',
  'تم حفظ اهتماماتك': 'Your interests were saved',
  'المجتمع': 'Community',
  'المجتمع غير موجود': 'Community not found',
  'إدارة المجتمع': 'Manage community',
  'إبلاغ عن المجتمع': 'Report community',
  'مغادرة المجتمع': 'Leave community',
  'مغادرة المجتمع؟': 'Leave this community?',
  'مغادرة': 'Leave',
  'حذف': 'Delete',
  'إبلاغ': 'Report',
  'اكتب منشوراً للمجتمع...': 'Write a post for the community...',
  'لا توجد منشورات بعد': 'No posts yet',
  'هذا مجتمع خاص. انضم ليظهر لك محتواه.': 'This is a private community. Join to see its content.',
  'لا توجد تعليقات بعد': 'No comments yet',
  'اكتب تعليقاً...': 'Write a comment...',
  'انضم للمجتمع لتتمكن من التعليق': 'Join the community to comment',
  'الأعضاء': 'Members',
  'التعديل': 'Edit',
  'لا توجد طلبات انضمام': 'No join requests',
  'تم الرفض': 'Rejected',
  'تمت الموافقة': 'Approved',
  'المالك': 'Owner',
  'مشرف': 'Moderator',
  'عضو عادي': 'Member',
  'ترقية إلى مشرف': 'Promote to moderator',
  'إلغاء الإشراف': 'Remove moderator role',
  'إزالة من المجتمع': 'Remove from community',
  'تمت الإزالة': 'Removed',
  'تم التحديث': 'Updated',
  'تم الحفظ': 'Saved',
  'حذف المجتمع': 'Delete community',
  'حذف المجتمع نهائياً؟': 'Delete this community permanently?',
  'سيتم حذف كل المنشورات والتعليقات والأعضاء ولا يمكن التراجع.': 'All posts, comments and members will be deleted. This cannot be undone.',
  'سبب الإبلاغ': 'Reason for report',
  'محتوى مسيء أو كراهية': 'Abusive or hateful content',
  'تحرش أو تنمر': 'Harassment or bullying',
  'محتوى مزعج أو إعلانات': 'Spam or ads',
  'معلومات مضللة': 'Misinformation',
  'وصلت للحد الأقصى: 5 مجتمعات كمالك': 'Limit reached: 5 communities as owner',
  'اسم المجتمع مستخدم بالفعل': 'That community name is already taken',
  'ليست لديك صلاحية لهذا الإجراء': 'You don\'t have permission for this action',
  'حدث خطأ، حاول مرة أخرى': 'Something went wrong, try again',
  'مالك المجتمع لا يمكنه المغادرة، يمكنك حذف المجتمع بدلاً من ذلك': 'The owner cannot leave; you can delete the community instead',
  'المجتمعات تحتاج اتصالاً بالإنترنت وحساباً مسجّلاً': 'Communities need an internet connection and a signed-in account',
  'رياضة وكرة القدم': 'Sports & football',
  'ألعاب': 'Gaming',
  'تقنية': 'Technology',
  'تصوير': 'Photography',
  'موسيقى': 'Music',
  'لياقة': 'Fitness',
  'أزياء': 'Fashion',
  'ترفيه': 'Entertainment',
  'كرة القدم': 'Football',
  'رياضة': 'Sports',
  'ذكاء اصطناعي': 'AI',
  'أفلام': 'Movies',
  'فن': 'Art',
  'سفر': 'Travel',
  'هذا اللون لمشتركي ORX Plus': 'This color is for ORX Plus subscribers',
  'شارة ORX Plus بجانب اسمك': 'ORX Plus badge next to your name',
  'أولوية لمنشوراتك في الاكتشاف (3 أيام من نشرها)': 'Priority for your posts in Explore (for 3 days after posting)',
  'ألوان حصرية للتطبيق': 'Exclusive app colors',
  'لكل نوع إشعار قناة مستقلة بصوتها. اضغط على أي نوع لتغيير صوته أو اهتزازه من إعدادات أندرويد.': 'Each notification type has its own channel and sound. Tap one to change its sound or vibration in Android settings.',
  'الرسائل (ORX Pulse)': 'Messages (ORX Pulse)',
  'طلبات المتابعة (ORX Request)': 'Follow requests (ORX Request)',
  'التفاعلات والتعليقات (ORX Soft)': 'Activity and comments (ORX Soft)',
  'تعذر فتح إعدادات الصوت': "Couldn't open sound settings",
  'إضافة صديق': 'Add friend',
  'ابدأ المحادثة': 'Start a conversation',
  'ابحث في المحادثات': 'Search chats',
  'إنشاء مجموعتي': 'Create my group',
  'أنت فقط اللي بتضيف الأعضاء': 'Only you can add members',
  'مفيش محادثات لسه': 'No chats yet',
  'مفيش نتائج': 'No results',
  'دوّر على أجهزة قريبة منك وابدأ أول محادثة': 'Look for nearby devices and start your first chat',
  'جرّب كلمة تانية': 'Try another word',
  'الأجهزة القريبة': 'Nearby devices',
  'اتصل بأصحابك القريبين منك من غير إنترنت': 'Connect with friends near you, no internet needed',
  'ابدأ البحث': 'Start searching',
  'جاري البحث عن أجهزة قريبة...': 'Searching for nearby devices...',
  'متصل': 'Connected',
  'أجهزة متاحة': 'Available devices',
  'اتصال': 'Connect',
  'مفيش أجهزة لسه': 'No devices yet',
  'اتأكد إن التاني فاتح ORX وعامل بحث': 'Make sure the other person has ORX open and is searching',
  'تعذر رفع الملف': "Couldn't upload the file",
  'الإنترنت لسه بيتجهز، جرّب بعد ثواني': 'The internet connection is still getting ready, try again in a few seconds',
  'ابحث باسم المستخدم': 'Search by username',
  'اسمح للتطبيق باستخدام المايك': 'Allow the app to use the microphone',
  'تعذر بدء التسجيل': "Couldn't start recording",
  'نسخ': 'Copy',
  'منشور جديد': 'New post',
  'أضف صورة (اختياري)': 'Add a photo (optional)',
  'اكتب تعليق...': 'Write a comment...',
  'تم النشر': 'Posted',
  'تمت المشاركة': 'Shared',
  'مشاركة في محادثة': 'Share in a chat',
  'مفيش محادثات تشارك فيها لسه': 'No chats to share in yet',
  'لا أحد هنا لسه': 'No one here yet',
  'لون التطبيق': 'App color',
  'الوضع': 'Mode',
  'تلقائي': 'Auto',
  'فاتح': 'Light',
  'داكن': 'Dark',
  'الصورة بتتحمل لما تتصل بصاحبها': 'The picture loads when you connect with its owner',
  'اكتب منشور جديد...': 'Write a new post...',
  'اقتراحات للمتابعة': 'Suggested to follow',
  'مفيش منشورات لسه': 'No posts yet',
  'تابع ناس من ملفاتهم الشخصية أو انشر أول منشور ليك': 'Follow people from their profiles or publish your first post',
  'منشورات': 'Posts',
  'متابعون': 'Followers',
  'المتابعون': 'Followers',
  'يتابع': 'Following',
  'متصل بالإنترنت': 'Online',
  'صديقك': 'Your friend',
  'لك': 'For You',
  'أتابعهم': 'Following',
  'الأصدقاء': 'Friends',
  'بحث': 'Search',
  'طلب توثيق': 'Request verification',
  'طلبات التوثيق': 'Verification requests',
  'هيوصل الطلب لمالك التطبيق. اكتب سبب قصير (اختياري).': 'The request goes to the app owner. Add a short reason (optional).',
  'مثال: صانع محتوى / شركة': 'e.g. creator / company',
  'تم إرسال طلب التوثيق': 'Verification request sent',
  'تعذر إرسال الطلب': 'Could not send the request',
  'تعذر تحميل بيانات الشخص': 'Could not load this person',
  'مفيش طلبات توثيق': 'No verification requests',
  'الطلبات الجديدة هتظهر هنا': 'New requests will show up here',
  'توثيق': 'Verify',
  'خصوصية الحساب': 'Account privacy',
  'حساب عام': 'Public',
  'إدارة الحساب': 'Manage account',
  'أي حد يقدر يتابعك مباشرة ويشوف منشوراتك وقصصك': 'Anyone can follow you directly and see your posts and stories',
  'متابعوني': 'Followers',
  'الطلبات': 'Requests',
  'عايز يتابعك': 'wants to follow you',
  'اقبل طلبه عشان يشوف منشوراتك الخاصة.': 'Approve his request to let him see your private posts.',
  'مفيش طلبات': 'No requests',
  'طلبات المتابعة على حسابك الخاص هتظهر هنا': 'Follow requests for your private account will appear here',
  'مفيش حد هنا لسه': 'Nobody here yet',
  'ابحث عن ناس وتابعهم من المنشورات': 'Find people and follow them from posts',
  'مفيش نتائج للبحث': 'No search results',
  'ابحث عن شخص...': 'Search for a person...',
  'طلبات أرسلتها': 'Requests you sent',
  'إلغاء الطلب': 'Cancel request',
  'طلب متابعة': 'Request to follow',
  'حساب خاص': 'Private account',
  'تابع الحساب ده عشان تشوف منشوراته': 'Follow this account to see its posts',
  'الناس بتطلب متابعتك وانت بتوافق، ومنشوراتك وقصصك تظهر للمتابعين المقبولين بس': 'People request to follow you and you approve. Your posts and stories are visible to approved followers only',
  'إظهار حالة الاتصال': 'Show online status',
  'متصل الآن وآخر ظهور. لو قفلتها مش هتشوف حالة الناس كمان': 'Online now and last seen. If you turn it off you will not see others status either',
  'الأصدقاء والمتابعون': 'Friends & followers',
  'المتابعة بتحتاج إنترنت': 'Following needs internet',
  'تعذر إلغاء المتابعة': 'Could not unfollow',
  'تعذرت المتابعة': 'Could not follow',
  'لازم تكون متصل بالإنترنت': 'You need to be online',
  'تعذر حفظ الإعداد': 'Could not save the setting',
  'تعذر تنفيذ العملية': 'Could not complete the action',
  'تعذر فتح المحادثة': 'Could not open the chat',
  'حساب جديد': 'New account',
  'تسجيل الدخول': 'Log in',
  'دخول': 'Log in',
  'إنشاء حساب': 'Create account',
  'كلمة السر': 'Password',
  'تأكيد كلمة السر': 'Confirm password',
  'لو نسيت كلمة السر مفيش استرجاع للحساب، فاحفظها كويس': 'If you forget your password the account cannot be recovered, so keep it safe',
  'تسجيل الخروج': 'Log out',
  'خروج': 'Log out',
  'تأكيد': 'Confirm',
  'هتتمسح المحادثات والبيانات اللي على الجهاز ده. لما تدخل تاني بحسابك هترجع منشوراتك وبياناتك من السيرفر، لكن مش المحادثات القديمة.': 'Chats and data on this device will be erased. When you log in again your posts and data come back from the server, but not old chats.',
  'القائمة': 'Menu',
  'المظهر والإعدادات': 'Appearance & settings',
  'تقديم بلاغ': 'Report a problem',
  'المساعدة والدعم': 'Help & support',
  'لو شفت مستخدم أو منشور أو ريل مخالف: اضغط على ⋮ جنبه واختار "إبلاغ".': 'If you see a user, post or reel that breaks the rules: tap ⋮ next to it and choose "Report".',
  'وللبلاغات التانية أو أي مشكلة، ابعت لنا على الإيميل:': 'For anything else, email us at:',
  'لأي استفسار أو مشكلة، تواصل معانا على الإيميل:': 'For any question or problem, contact us at:',
  'تم النسخ': 'Copied',
  'الرئيسية': 'Home',
  'اكتشف': 'Discover',
  'الإشعارات': 'Notifications',
  'مفيش إشعارات': 'No notifications',
  'إشعارات الرسائل والمتابعات والتعليقات هتظهر هنا قريباً': 'Message, follow and comment notifications will show up here soon',
  'ابحث عن أشخاص ومنشورات...': 'Search people and posts...',
  'مفيش نتايج': 'No results',
  'قصة بنص': 'Text story',
  'تعديل الغلاف': 'Edit cover',
  'نص على الغلاف': 'Text on cover',
  'تم تحديث الغلاف': 'Cover updated',
  'تعذر تحديث الغلاف': 'Could not update cover',
  'اسحب لاختيار لقطة الغلاف': 'Drag to pick the cover frame',
  'جاري الاتصال بالإنترنت...': 'Connecting to the internet...',
  'تعديل الملف': 'Edit profile',
  'إلغاء المتابعة': 'Unfollow',
  'متابعة': 'Follow',
  'رسالة': 'Message',
  'مفيش منشورات': 'No posts',
  'انشر أول منشور ليك': 'Publish your first post',
  'لسه ما نشرش حاجة': "Hasn't posted anything yet",
  'جاري التسجيل...': 'Recording...',
  'اكتب رسالة': 'Write a message',
  'ابعت أول رسالة 👋': 'Send the first message 👋',
  '🎤 رسالة صوتية': '🎤 Voice message',
  '📷 صورة': '📷 Photo',
  'اللغة': 'Language',
  'سياسة الخصوصية': 'Privacy policy',
  'بالمتابعة أنت توافق على سياسة الخصوصية': 'By continuing you agree to the Privacy Policy',
  'ريل جديد': 'New reel',
  'ريلز': 'Reels',
  'تصوير فيديو': 'Record video',
  'من المعرض': 'From gallery',
  'الفيديو كبير، الحد الأقصى 45 ميجا': 'The video is too large, max 45 MB',
  'تعذر رفع الفيديو': "Couldn't upload the video",
  'تم نشر الريل': 'Reel posted',
  'تعذر نشر الريل': "Couldn't post the reel",
  'مفيش ريلز لسه': 'No reels yet',
  'انشر أول ريل': 'Post the first reel',
  'أصدقائي': 'Friends',
  'اكتشاف': 'Explore',
  'مفيش حاجة للاكتشاف لسه': 'Nothing to explore yet',
  'تعذر النشر على الإنترنت، اتحفظ عندك وهيوصل للقريبين منك':
      "Couldn't post online. Saved on your phone and will reach people near you",
  'تعذر نشر القصة على الإنترنت، اتحفظت للقريبين منك': "Couldn't post the story online. Saved for people near you",
  'تعذر تسجيل الإعجاب': "Couldn't register the like",
  'الدردشة عبر الإنترنت': 'Chat over the internet',
  'لو قفلتها، الرسائل بتتبعت بس لما تكونوا قريبين من بعض (بلوتوث)':
      'If off, messages are sent only when you are near each other (Bluetooth)',
  'بحث عن أجهزة قريبة': 'Find nearby devices',
  'الفيديو مش شغال': "The video can't be played",
  'إبلاغ عن المحتوى': 'Report content',
  'إبلاغ عن المستخدم': 'Report user',
  'حظر المستخدم': 'Block user',
  'إلغاء الحظر': 'Unblock',
  'تم الحظر': 'User blocked',
  'تم إلغاء الحظر': 'User unblocked',
  'محتوى مزعج أو سبام': 'Spam',
  'محتوى غير لائق': 'Inappropriate content',
  'تحرش أو إساءة': 'Harassment or abuse',
  'انتحال شخصية': 'Impersonation',
  'سبب آخر': 'Other',
  'تفاصيل إضافية (اختياري)': 'More details (optional)',
  'إرسال': 'Send',
  'الإبلاغ يحتاج إنترنت': 'Reporting needs internet',
  'تم إرسال البلاغ، شكراً لك': 'Report sent, thank you',
  'تعذر إرسال البلاغ': "Couldn't send the report",
  'الحسابات المحظورة': 'Blocked accounts',
  'مفيش حسابات محظورة': 'No blocked accounts',
  'حذف الحساب': 'Delete account',
  'هيتم حذف حسابك وكل بياناتك نهائياً من السيرفر ومن الجهاز: الملف الشخصي والمنشورات والقصص والتعليقات والرسائل. مينفعش نرجّعها بعد كده.': 'Your account and all your data will be permanently deleted from the server and from this device: profile, posts, stories, comments and messages. This cannot be undone.',
  'حذف نهائي': 'Delete permanently',
  'لازم تكون متصل بالإنترنت عشان تحذف الحساب': 'You must be online to delete your account',
  'تعذر حذف الحساب من السيرفر، جرّب تاني': "Couldn't delete the account from the server, try again",
  'التعليقات': 'Comments',
  'التعليقات بتحتاج إنترنت': 'Comments need internet',
  'تعذر إرسال التعليق': "Couldn't send the comment",
  'مفيش تعليقات لسه': 'No comments yet',
  'كن أول من يعلّق': 'Be the first to comment',
  'إعادة ضبط التطبيق': 'Reset app',
  'إعادة ضبط': 'Reset',
  'هيتمسح كل اللي على الجهاز ده (المحادثات والمفاتيح والإعدادات) وترجع تسجّل من الأول باسم مستخدم جديد. حسابك القديم على السيرفر مش هيتحذف (لو عايز تحذفه استخدم حذف الحساب).': 'Everything on this device (chats, keys, settings) will be erased and you will sign up again with a new username. Your old account on the server is not deleted (use Delete account for that).',
  'حروف إنجليزية وأرقام و _ فقط، ومينفعش تتغيّر بعد كده': 'English letters, digits and _ only. It cannot be changed later',
  'السيرفر مشغول، جرّب بعد شوية': 'The server is busy, try again shortly',
  'الاسم متاح ✓': 'Name is available ✓',
  'بنتأكد من الاسم...': 'Checking the name...',
  'الاسم ده محجوز لشخص تاني، اختار اسم مختلف': 'This username belongs to someone else, choose a different one',
};

final _enPat = <(RegExp, String Function(RegExpMatch))>[
  (RegExp(r'^منذ (\d+) د$'), (m) => '${m[1]}m ago'),
  (RegExp(r'^منذ (\d+) س$'), (m) => '${m[1]}h ago'),
  (RegExp(r'^منذ (\d+) يوم$'), (m) => '${m[1]}d ago'),
  (RegExp(r'^(\d+) أعضاء$'), (m) => '${m[1]} members'),
  (RegExp(r'^@(.+) مش متاح على الإنترنت$'), (m) => "@${m[1]} isn't available online"),
  (RegExp(r'^اتصال مع @(.+)$'), (m) => 'Connect with @${m[1]}'),
  (RegExp(r'^اسم المستخدم @(.+) مستخدم على الإنترنت من حساب تاني$'),
      (m) => 'The username @${m[1]} is already taken online by another account'),
  (RegExp(r'^تحذير: @(.+) بيستخدم مفتاح مختلف عن اللي نعرفه، اتجاهل$'),
      (m) => 'Warning: @${m[1]} is using a different key than the one we know. Ignored'),
  (RegExp(r'^تحذير: @(.+) بيستخدم مفتاح مختلف عن اللي نعرفه$'),
      (m) => 'Warning: @${m[1]} is using a different key than the one we know'),
  (RegExp(r'^تعذر إضافة @(.+)$'), (m) => "Couldn't add @${m[1]}"),
  (RegExp(r'^تعذر التسجيل على الإنترنت \((.+)\)$'), (m) => "Couldn't register online (${m[1]})"),
  (RegExp(r'^تعذر تسجيل الدخول للسيرفر \((.+)\)$'), (m) => "Couldn't sign in to the server (${m[1]})"),
  (RegExp(r'^رمز التأكيد: (.+)\nلازم يكون نفس الرمز عند الطرف التاني$', dotAll: true),
      (m) => 'Confirmation code: ${m[1]}\nBoth devices must show the same code'),
  (RegExp(r'^أنت: (.*)$', dotAll: true), (m) => 'You: ${T(m[1]!)}'),
];

String T(String s) {
  if (!isEn) return s;
  final d = _en[s];
  if (d != null) return d;
  for (final r in _enPat) {
    final m = r.$1.firstMatch(s);
    if (m != null) return r.$2(m);
  }
  return s;
}

class Text extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final TextDirection? textDirection;
  const Text(this.data,
      {super.key, this.style, this.textAlign, this.maxLines, this.overflow, this.softWrap, this.textDirection});
  @override
  Widget build(BuildContext c) {
    Localizations.localeOf(c);
    return fw.Text(T(data),
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
        softWrap: softWrap,
        textDirection: textDirection);
  }
}

const _policyAr = """سياسة الخصوصية لتطبيق ORX
آخر تحديث: 30 أكتوبر 2026

1) من نحن
ORX تطبيق دردشة يعمل عبر البلوتوث والاتصال القريب، وعبر الإنترنت. توضح هذه السياسة المعلومات التي يتعامل معها التطبيق. للتواصل: $kContactEmail

2) المعلومات التي تقدمها
• اسم المستخدم والاسم وصورة الملف ونبذة قصيرة.
• الرسائل والصور والتسجيلات الصوتية والمنشورات والريلز (مقاطع الفيديو القصيرة) والقصص والتعليقات التي ترسلها.
• مفاتيح تشفير تُنشأ على جهازك لإثبات هويتك وتشفير رسائلك.
• كلمة السر: تُعالج عبر مصادقة Supabase ولا نراها نحن. وتُحفظ على الخادم نسخة من مفتاحك الخاص مشفّرة بكلمة سرك، فلا يمكننا قراءتها. إذا نسيت كلمة السر فلا يمكن استرجاع الحساب.
• علاقات المتابعة وطلبات المتابعة، وكون حسابك عاما أو خاصا.
• التفاعلات (⚡) التي تضعها على المنشورات والقصص والتعليقات.

3) كيف تنتقل الرسائل
• الوضع القريب: تنتقل الرسائل مباشرة بين الجهازين عبر البلوتوث أو الواي فاي المباشر (Google Nearby Connections) ولا تمر عبر خوادمنا.
• وضع الإنترنت: تُشفَّر الرسائل على جهازك قبل رفعها. يخزن الخادم (المستضاف لدى Supabase) الرسالة المشفرة موجهة إلى معرّف حساب المستلم إلى أن يستلمها جهازه. وتُشفَّر الصور والتسجيلات والملفات المرسلة في المحادثات قبل الرفع. لا نستطيع قراءة محتوى رسائلك.
• ما يمكن للخادم رؤيته: معرّف الحساب، واسم المرسل، ومعرّف المستلم، ووقت وحجم الرسائل.

4) الملف العام والمحتوى العام
عند استخدام ميزات الإنترنت، تُخزَّن بيانات ملفك (اسم المستخدم، الاسم، النبذة، الصورة، المفاتيح العامة) على الخادم ويمكن لأي شخص العثور عليها بالبحث عن اسم المستخدم. لا تضع معلومات حساسة في ملفك. المنشورات والريلز والقصص والتعليقات وصورها وفيديوهاتها والإعجابات محتوى عام: تُخزَّن على الخادم دون تشفير من طرف إلى طرف ويمكن لمستخدمي التطبيق الآخرين رؤيتها. لا تنشر ما تريد إبقاءه خاصا. يمكنك الإبلاغ عن أي مستخدم أو محتوى وحظر أي مستخدم من داخل التطبيق، وقد نراجع البلاغات ونحذف المحتوى المخالف أو نوقف الحسابات المسيئة. كما نسجّل مشاهداتك للمنشورات والقصص وإعجاباتك على القصص ليرى صاحب المحتوى الأعداد فقط. وحالة اتصالك وآخر ظهور لك تظهر للمستخدمين الآخرين ما لم تُوقف خيار «إظهار حالة الاتصال» في التطبيق (وعند إيقافه لا ترى حالة الآخرين أيضا). وإذا جعلت حسابك خاصا فلا تظهر منشوراتك وقصصك إلا للمتابعين الذين توافق عليهم (يُطبَّق ذلك على الخادم)، بينما يمكن العثور على اسم المستخدم والاسم والنبذة والصورة بالبحث.

5) المعلومات المخزنة على جهازك
تُخزَّن المحادثات وجهات الاتصال والمنشورات والقصص والإعدادات ومفاتيحك الخاصة في مساحة التطبيق الخاصة على هاتفك. عند حذف التطبيق أو مسح بياناته تُحذف من جهازك ولا نستطيع استرجاعها.

6) الأذونات
• البلوتوث والأجهزة القريبة والموقع: يطلبها أندرويد للعثور على الأجهزة القريبة. لا نجمع موقعك ولا نخزنه.
• الميكروفون: فقط لتسجيل الرسائل الصوتية التي تختار إرسالها.
• الصور والملفات: فقط الصور التي تختارها بنفسك.
• الإنترنت: لاستخدام وضع الإنترنت.

7) ما لا نفعله
لا توجد إعلانات، ولا أدوات تحليل أو تتبع، ولا نبيع بياناتك ولا نشاركها مع المعلنين.

8) مزودو الخدمة
تستضيف Supabase قاعدة البيانات والمصادقة (اسم المستخدم وكلمة السر) وتخزين الملفات. وتستخدم خدمات Google لثلاثة أغراض: Firebase Cloud Messaging لإرسال الإشعارات، وGoogle Gemini لتشغيل مساعد ORX AI، وGoogle Fonts لتحميل الخطوط. تنطبق سياسات الخصوصية الخاصة بهذه الجهات على معالجتها.

9) الاحتفاظ والحذف
قد تبقى الرسائل والملفات المشفرة على الخادم إلى أن تُحذف، وقد نحذف القديم منها دوريا. يمكنك حذف حسابك وكل بياناتك المخزنة على الخادم (الملف العام والمنشورات والريلز والقصص والتعليقات والرسائل والملفات) في أي وقت من داخل التطبيق: القائمة الجانبية ثم إدارة الحساب ثم حذف الحساب. ويمكنك أيضا مراسلتنا على البريد أعلاه مع اسم المستخدم.

10) الأمان
نستخدم تشفيرا من طرف إلى طرف لرسائل الإنترنت. لا يوجد نظام آمن بالكامل، فحافظ على حماية هاتفك.

11) الأطفال
التطبيق غير موجه للأطفال دون 13 عاما (أو الحد الأدنى للسن في بلدك).

12) مساعد ORX AI
• عند استخدام ORX AI تُرسل رسائلك إلى خادمنا ثم إلى مزوّد ذكاء اصطناعي خارجي (حاليا Google Gemini) لتوليد الرد. هذه الرسائل لا تُشفَّر من طرف إلى طرف ويعالجها المزوّد وفق سياسته، فلا تكتب فيها كلمات سر أو أسرارا أو بيانات حساسة.
• نخزّن محادثاتك مع المساعد (رسائلك وردوده) في حسابك لتعود إليها. لا يستطيع مستخدم آخر قراءتها، ويمكنك حذف أي محادثة من داخل التطبيق.
• نسجّل عدد طلباتك فقط لتطبيق حدود الاستخدام ومنع الإساءة.
• قد يخطئ المساعد، فلا تعتمد عليه في أمور طبية أو قانونية أو مالية.

13) المجتمعات
• منشورات وتعليقات المجتمع العام ظاهرة لمستخدمي التطبيق. أما المجتمع الخاص فمحتواه للأعضاء المقبولين فقط، بينما يظهر اسمه ووصفه وصورته في البحث.
• تظهر أسماء الأعضاء لأعضاء المجتمع. ويستطيع مالك المجتمع ومشرفوه حذف المحتوى وإزالة الأعضاء.
• نستخدم الاهتمامات التي تختارها لاقتراح مجتمعات مناسبة لك.

14) النسخة الاحتياطية للمحادثات
نخزّن على الخادم نسخة من نصوص محادثاتك مشفّرة بمفتاح مشتق من هويتك، فلا نستطيع قراءتها. الغرض منها استرجاع المحادثات عند تغيير الجهاز. لا تشمل الصور والتسجيلات الصوتية، وتُحذف مع حذف حسابك.

15) الإشعارات
نخزّن رمز جهازك لإرسال الإشعارات عبر Firebase Cloud Messaging من Google. وتصلك إشعارات داخل التطبيق عند متابعة أحدهم لك أو إلغاء متابعته لك أو طلبه متابعتك.

16) الزيارات والإحصائيات
نحتسب زيارات الملف الشخصي (زيارة واحدة لكل زائر في اليوم). يرى صاحب الحساب الاحترافي الأعداد فقط دون هويات الزوار. ويظهر تخصص الحساب الاحترافي للمستخدمين الآخرين.

17) إعادة النشر (Relay)
عند عمل Relay لمنشور عام يظهر لمتابعيك باسم صاحبه الأصلي مع اسمك وتعليقك إن كتبت. لا يمكن إعادة نشر منشورات الحسابات الخاصة.

18) الخطوط
يحمّل التطبيق بعض الخطوط من خوادم Google Fonts عند أول استخدام، وقد يظهر عنوان الإنترنت (IP) لجوجل أثناء ذلك.

12) التغييرات
قد نحدّث هذه السياسة، وسيتغير تاريخ آخر تحديث أعلاه.

13) التواصل
$kContactEmail""";

const _policyEn = """ORX Privacy Policy
Last updated: October 30, 2026

1) Who we are
ORX is a chat app that works over Bluetooth / nearby connections and over the internet. This policy explains what information the app handles. Contact: $kContactEmail

2) Information you provide
• Your username, display name, profile photo and short bio.
• Messages, photos, voice messages, posts, reels (short videos), stories and comments you send.
• Cryptographic keys generated on your device to prove your identity and encrypt your messages.
• Password: handled by Supabase authentication and never visible to us. A copy of your private key is stored on the server encrypted with your password, so we cannot read it. If you forget your password the account cannot be recovered.
• Your follow relationships and follow requests, and whether your account is public or private.
• Reactions (⚡) you give to posts, stories and comments.

3) How messages travel
• Nearby mode: messages go directly between the two devices over Bluetooth or Wi-Fi Direct (Google Nearby Connections). They do not pass through our servers.
• Internet mode: messages are encrypted on your device before they are uploaded. Our server (hosted by Supabase) stores the encrypted message addressed to the recipient's account ID until their device collects it. Photos, voice messages and files sent in chats are encrypted before upload. We cannot read the content of your messages.
• What the server can see: the account ID, the sender's username, the recipient's ID, and the time and size of messages.

4) Public profile and public content
When you use internet features, your profile data (username, display name, bio, photo, public keys) is stored on the server and can be found by anyone who searches for your username. Do not put sensitive information in your profile. Posts, reels, stories, comments, their photos and videos, and likes are public content: they are stored on the server without end-to-end encryption and can be seen by other users of the app. Do not publish anything you want to keep private. You can report any user or content and block any user from inside the app. We may review reports and remove violating content or suspend abusive accounts. We also record which posts and stories you view and your likes on stories, so that the content owner can see counts only. Your online status and last-seen time are visible to other users unless you turn off "Show online status" in the app (if you turn it off you also do not see others' status). If you set your account to private, your posts and stories are visible only to followers you approve (enforced on the server), while your username, name, bio and photo can still be found by search.

5) Information stored on your device
Chats, contacts, posts, stories, settings and your private keys are kept in the app's private storage on your phone. If you uninstall the app or clear its data they are deleted from your device, and we cannot restore them.

6) Permissions
• Bluetooth / Nearby devices and Location: required by Android to find nearby devices. We do not collect or store your location.
• Microphone: only to record voice messages that you choose to send.
• Photos and files: only the pictures you choose yourself.
• Internet: to use internet mode.

7) What we do not do
No ads, no analytics or tracking tools, and we do not sell or share your data with advertisers.

8) Service providers
Supabase hosts the database, authentication (username and password) and file storage. We also use Google services for three purposes: Firebase Cloud Messaging for notifications, Google Gemini to power the ORX AI assistant, and Google Fonts to load fonts. Their own privacy policies apply to their processing.

9) Retention and deletion
Encrypted messages and files may stay on the server until they are deleted, and we may delete old ones periodically. You can delete your account and all your server-side data (public profile, posts, reels, stories, comments, messages and files) at any time from inside the app: side menu, then Account management, then Delete account. You can also email us at the address above with your username.

10) Security
We use end-to-end encryption for internet messages. No system is perfectly secure, so keep your phone protected.

11) Children
The app is not directed at children under 13 (or the minimum age in your country).

12) ORX AI assistant
• When you use ORX AI, your messages are sent to our server and then to an external AI provider (currently Google Gemini) to generate a reply. These messages are not end-to-end encrypted and are processed by the provider under its own policy, so do not type passwords, secrets or sensitive data.
• We store your conversations with the assistant (your messages and its replies) in your account so you can return to them. Other users cannot read them, and you can delete any conversation in the app.
• We only log how many requests you make, to enforce usage limits and prevent abuse.
• The assistant can be wrong; do not rely on it for medical, legal or financial matters.

13) Communities
• Posts and comments in public communities are visible to app users. A private community's content is for approved members only, while its name, description and picture appear in search.
• Member names are visible to the community's members. Community owners and moderators can delete content and remove members.
• We use the interests you pick to suggest communities for you.

14) Chat backup
We store on the server a copy of your chat text encrypted with a key derived from your identity, so we cannot read it. Its purpose is to restore your chats when you change devices. It does not include images or voice recordings, and it is deleted when you delete your account.

15) Notifications
We store your device token to send notifications through Google's Firebase Cloud Messaging. You also receive in-app notifications when someone follows you, unfollows you or requests to follow you.

16) Visits and statistics
We count profile visits (one visit per visitor per day). The owner of a professional account sees counts only, not who visited. A professional account's category is visible to other users.

17) Relay (reposts)
When you Relay a public post, it appears to your followers under its original author's name, together with your name and your comment if you wrote one. Posts of private accounts cannot be relayed.

18) Fonts
The app loads some fonts from Google Fonts servers on first use, which may expose your IP address to Google.

19) Changes
We may update this policy; the date above will change.

20) Contact
$kContactEmail""";

class PolicyPage extends StatelessWidget {
  const PolicyPage({super.key});
  @override
  Widget build(BuildContext c) {
    Localizations.localeOf(c);
    return Scaffold(
      appBar: AppBar(title: const Text('سياسة الخصوصية')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: SelectableText(isEn ? _policyEn : _policyAr, style: const TextStyle(fontSize: 15, height: 1.6)),
      ),
    );
  }
}

bool fcmOn = false;
String fcmErr = '';

@pragma('vm:entry-point')
Future<void> orxBgHandler(RemoteMessage m) async {}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final d = await getApplicationDocumentsDirectory();
    final f = File('${d.path}/orx_data2.json');
    if (await f.exists()) {
      final j = jsonDecode(await f.readAsString());
      final a = j['accent'];
      if (a is int && a >= 0 && a < accents.length) accentIdx.value = a;
      final lg = j['lang'];
      if (lg == 'ar' || lg == 'en') langCode.value = lg;
      final t = j['tmode'];
      if (t is int && t >= 0 && t < ThemeMode.values.length) themeMode.value = ThemeMode.values[t];
    }
  } catch (_) {}
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(orxBgHandler);
    fcmOn = true;
  } catch (e) {
    fcmErr = '$e';
  }
  runApp(const App());
}

ThemeData orxTheme(Brightness b, [Color? sc]) {
  var cs = ColorScheme.fromSeed(seedColor: sc ?? seed, brightness: b);
  if (b == Brightness.dark) {
    cs = cs.copyWith(
      surface: const Color(0xFF060C24),
      surfaceContainerLowest: const Color(0xFF040919),
      surfaceContainerLow: const Color(0xFF0A1230),
      surfaceContainer: const Color(0xFF0E1736),
      surfaceContainerHigh: const Color(0xFF131D40),
      surfaceContainerHighest: const Color(0xFF1A2550),
      outlineVariant: cs.primary.withOpacity(0.25),
    );
  }
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surface,
    textTheme: ThemeData(brightness: b, useMaterial3: true).textTheme.apply(fontFamily: GoogleFonts.cairo().fontFamily),
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.cairo(fontSize: 20, fontWeight: FontWeight.w800, color: cs.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    chipTheme: ChipThemeData(shape: const StadiumBorder(), side: BorderSide(color: cs.outlineVariant.withAlpha(90))),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size(64, 46)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: const StadiumBorder(), minimumSize: const Size(64, 46)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    popupMenuTheme: PopupMenuThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

InputDecoration fld(BuildContext c, {String? label, String? hint, IconData? icon}) {
  final cs = Theme.of(c).colorScheme;
  OutlineInputBorder ob([Color? col]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: col == null ? BorderSide.none : BorderSide(color: col, width: 1.6),
      );
  return InputDecoration(
    labelText: label == null ? null : T(label),
    hintText: hint == null ? null : T(hint),
    prefixIcon: icon == null ? null : Icon(icon),
    filled: true,
    fillColor: cs.surfaceContainerHigh,
    border: ob(),
    enabledBorder: ob(),
    focusedBorder: ob(cs.primary),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  );
}

class OrxScroll extends MaterialScrollBehavior {
  const OrxScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) => child;
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext c) => ValueListenableBuilder<String>(
        valueListenable: langCode,
        builder: (c, lg, _) => ValueListenableBuilder<int>(
          valueListenable: accentIdx,
          builder: (c, ai, _) => ValueListenableBuilder<ThemeMode>(
            valueListenable: themeMode,
            builder: (c, tm, _) => MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'ORX',
              locale: Locale(lg),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              scrollBehavior: const OrxScroll(),
              themeMode: tm,
              theme: orxTheme(Brightness.light, accents[ai]),
              darkTheme: orxTheme(Brightness.dark, accents[ai]),
              home: const Splash(),
            ),
          ),
        ),
      );
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController ac =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..forward();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2300), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => const Home(),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ));
    });
  }

  @override
  void dispose() {
    ac.dispose();
    super.dispose();
  }

  double _t(double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((ac.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mid = Color.lerp(cs.primary, cs.tertiary, 0.6)!;
    const letters = ['O', 'R', 'X'];
    return Scaffold(
      body: AnimatedBuilder(
        animation: ac,
        builder: (c, _) {
          final glow = _t(0.0, 0.6);
          final logoT = _t(0.05, 0.5, Curves.easeOutBack);
          final ring = _t(0.25, 0.85);
          final tag = _t(0.62, 0.9);
          return Stack(children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.1),
                    radius: 0.85,
                    colors: [cs.primary.withOpacity(0.22 * glow), Colors.transparent],
                  ),
                ),
              ),
            ),
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(alignment: Alignment.center, children: [
                    Opacity(
                      opacity: ((1 - ring) * 0.55).clamp(0.0, 1.0),
                      child: Container(
                        width: 96 + 120 * ring,
                        height: 96 + 120 * ring,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30 + 60 * ring),
                          border: Border.all(color: cs.primary, width: 2),
                        ),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.6 + 0.4 * logoT,
                      child: Opacity(
                        opacity: logoT.clamp(0.0, 1.0),
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            gradient: LinearGradient(
                                begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [cs.primary, mid]),
                            boxShadow: [BoxShadow(color: cs.primary.withOpacity(0.55), blurRadius: 36, spreadRadius: 2)],
                          ),
                          child: Icon(Icons.chat_bubble_rounded, size: 48, color: cs.onPrimary),
                        ),
                      ),
                    ),
                  ]),
                ),
                Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
                  for (var i = 0; i < 3; i++)
                    Builder(builder: (_) {
                      final lt = _t(0.4 + i * 0.1, 0.65 + i * 0.1);
                      return Opacity(
                        opacity: lt,
                        child: Transform.translate(
                          offset: Offset(0, 16 * (1 - lt)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: ShaderMask(
                              blendMode: BlendMode.srcIn,
                              shaderCallback: (r) => LinearGradient(colors: [cs.primary, mid]).createShader(r),
                              child: fw.Text(letters[i],
                                  style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white)),
                            ),
                          ),
                        ),
                      );
                    }),
                ]),
                const SizedBox(height: 10),
                Opacity(
                  opacity: tag,
                  child: Transform.translate(
                    offset: Offset(0, 8 * (1 - tag)),
                    child: Text('دردشة بدون إنترنت',
                        style: TextStyle(color: cs.onSurfaceVariant, letterSpacing: 0.5)),
                  ),
                ),
              ]),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 72,
              child: Center(
                child: Container(
                  width: 110,
                  height: 3,
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                      color: cs.onSurface.withOpacity(0.08), borderRadius: BorderRadius.circular(2)),
                  child: Container(
                    width: 110 * ac.value,
                    height: 3,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(2),
                      gradient: LinearGradient(colors: [cs.primary, mid]),
                      boxShadow: [BoxShadow(color: cs.primary.withOpacity(0.7), blurRadius: 8)],
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

const sbUrl = 'https://leotxhvwrbuqjssdyqav.supabase.co';
// اسم الـ Edge Function الخاصة بـ ORX AI في Supabase (من رابطها: /functions/v1/<الاسم>)
const kAiFn = 'dynamic-api';
// رابط تحميل التطبيق اللي بيظهر في رسالة الدعوة (بيشاور على آخر Release تلقائي)
const kInviteUrl = 'https://github.com/orxchat/orx-chat/releases/latest/download/orx-chat.apk';
const sbKey = 'sb_publishable_fjjlcGPmqjvJN9iXDsSvVQ_OHOxCLfo';

/// Minimal Supabase client (auth + REST + storage) over dart:io, no extra packages.
class Cloud {
  final HttpClient hc = HttpClient()..connectionTimeout = const Duration(seconds: 12);
  String? at, rt, uid;
  String err = '', lastEx = '';
  DateTime exp = DateTime.fromMillisecondsSinceEpoch(0);
  String get noNet =>
      'مفيش اتصال بالإنترنت (${lastEx.length > 90 ? lastEx.substring(0, 90) : lastEx})';
  void Function()? onSession;
  bool dead = false;

  Future<(int, dynamic)> rest(String method, String path,
      {Object? body, Map<String, String>? headers, bool auth = true}) async {
    try {
      final r = await hc.openUrl(method, Uri.parse('$sbUrl$path')).timeout(const Duration(seconds: 15));
      r.headers.set('apikey', sbKey);
      if (auth && at != null) r.headers.set('Authorization', 'Bearer $at');
      if (body != null) r.headers.set('Content-Type', 'application/json');
      headers?.forEach((k, v) => r.headers.set(k, v));
      if (body != null) r.add(utf8.encode(jsonEncode(body)));
      final res = await r.close().timeout(const Duration(seconds: 20));
      final txt = await res.transform(utf8.decoder).join();
      dynamic js;
      try {
        js = txt.isEmpty ? null : jsonDecode(txt);
      } catch (_) {
        js = txt;
      }
      return (res.statusCode, js);
    } catch (e) {
      lastEx = e.toString();
      return (-1, null);
    }
  }

  Future<bool> upload(String path, List<int> data, String type) async {
    try {
      final r = await hc.openUrl('POST', Uri.parse('$sbUrl/storage/v1/object/orx/$path'));
      r.headers.set('apikey', sbKey);
      r.headers.set('Authorization', 'Bearer $at');
      r.headers.set('Content-Type', type);
      r.contentLength = data.length;
      r.add(data);
      final res = await r.close();
      await res.drain();
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  Future<bool> uploadFile(String path, File f, String type) async {
    try {
      final r = await hc.openUrl('POST', Uri.parse('$sbUrl/storage/v1/object/orx/$path'));
      r.headers.set('apikey', sbKey);
      r.headers.set('Authorization', 'Bearer $at');
      r.headers.set('Content-Type', type);
      r.contentLength = await f.length();
      await r.addStream(f.openRead());
      final res = await r.close();
      await res.drain();
      return res.statusCode == 200 || res.statusCode == 201;
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List?> download(String path) async {
    try {
      final r = await hc.getUrl(Uri.parse('$sbUrl/storage/v1/object/public/orx/$path'));
      final res = await r.close();
      if (res.statusCode != 200) {
        await res.drain();
        return null;
      }
      final b = BytesBuilder(copy: false);
      await for (final c in res) {
        b.add(c);
      }
      return b.takeBytes();
    } catch (_) {
      return null;
    }
  }

  void _ses(Map j) {
    at = j['access_token'] as String?;
    rt = j['refresh_token'] as String?;
    final u = j['user'];
    if (u is Map) uid = u['id'] as String?;
    final ea = j['expires_at'];
    exp = ea is int
        ? DateTime.fromMillisecondsSinceEpoch(ea * 1000)
        : DateTime.now().add(Duration(seconds: (j['expires_in'] ?? 3600) as int));
    onSession?.call();
  }

  String _msg(dynamic js) =>
      js is Map ? (js['msg'] ?? js['error_description'] ?? js['message'] ?? js['error'] ?? '').toString() : '';

  Future<bool> ensure() async {
    if (at != null && DateTime.now().isBefore(exp.subtract(const Duration(minutes: 2)))) return true;
    if (rt != null) {
      final r = await rest('POST', '/auth/v1/token?grant_type=refresh_token',
          body: {'refresh_token': rt}, auth: false);
      if (r.$1 == 200 && r.$2 is Map) {
        _ses(r.$2 as Map);
        return true;
      }
      if (r.$1 == -1) {
        err = noNet;
        return false;
      }
      if (r.$1 >= 500 || r.$1 == 429) {
        err = 'السيرفر مشغول، جرّب بعد شوية';
        return false;
      }
      at = null;
      rt = null;
      uid = null;
    }
    dead = true;
    err = 'الجلسة انتهت أو الحساب مش موجود على السيرفر. اعمل تسجيل خروج من القايمة وادخل من جديد';
    return false;
  }

  /// null = نجح، غير كده كود الخطأ
  Future<String?> signUp(String email, String pw) async {
    final r = await rest('POST', '/auth/v1/signup', body: {'email': email, 'password': pw}, auth: false);
    if (r.$1 == -1) return 'net';
    if (r.$1 == 200 && r.$2 is Map && (r.$2 as Map)['access_token'] != null) {
      dead = false;
      _ses(r.$2 as Map);
      return null;
    }
    final m = _msg(r.$2).toLowerCase();
    if (m.contains('already') || m.contains('registered')) return 'taken';
    if (r.$1 == 200) return 'confirm';
    if (m.contains('password')) return 'weak';
    if (m.contains('not allowed') || m.contains('disabled')) return 'disabled';
    return 'err:${r.$1}';
  }

  Future<String?> signIn(String email, String pw) async {
    final r = await rest('POST', '/auth/v1/token?grant_type=password',
        body: {'email': email, 'password': pw}, auth: false);
    if (r.$1 == -1) return 'net';
    if (r.$1 == 200 && r.$2 is Map && (r.$2 as Map)['access_token'] != null) {
      dead = false;
      _ses(r.$2 as Map);
      return null;
    }
    final m = _msg(r.$2).toLowerCase();
    if (m.contains('confirm')) return 'confirm';
    if (r.$1 == 400 || r.$1 == 401 || r.$1 == 422) return 'bad';
    return 'err:${r.$1}';
  }
}

class ReelPlayer extends StatefulWidget {
  final String url;
  final bool active;
  const ReelPlayer(this.url, this.active, {super.key});
  @override
  State<ReelPlayer> createState() => _ReelPlayerState();
}

class _ReelPlayerState extends State<ReelPlayer> {
  late final VideoPlayerController c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool ready = false, failed = false;

  @override
  void initState() {
    super.initState();
    c.initialize().then((_) {
      if (!mounted) return;
      c.setLooping(true);
      setState(() => ready = true);
      if (widget.active) c.play();
    }).catchError((_) {
      if (mounted) setState(() => failed = true);
    });
  }

  @override
  void didUpdateWidget(ReelPlayer o) {
    super.didUpdateWidget(o);
    if (!ready) return;
    if (widget.active) {
      c.play();
    } else {
      c.pause();
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return const Center(child: Icon(Icons.error_outline, color: Colors.white54, size: 48));
    if (!ready) return const Center(child: CircularProgressIndicator());
    return GestureDetector(
      onTap: () => setState(() {
        if (c.value.isPlaying) {
          c.pause();
        } else {
          c.play();
        }
      }),
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
        ),
      ),
    );
  }
}

class Prof {
  final String u, n;
  final String? a, k, sd, bio;
  Prof(this.u, this.n, {this.a, this.k, this.sd, this.bio});
  Map toJson() => {'u': u, 'n': n, 'a': a, 'k': k, 'sd': sd, 'b': bio};
  factory Prof.fromJson(Map j) => Prof(j['u'], j['n'], a: j['a'], k: j['k'], sd: j['sd'], bio: j['b']);
}

class Grp {
  final String o;
  String n;
  List<String> m;
  Grp(this.o, this.n, this.m);
  Map toJson() => {'o': o, 'n': n, 'm': m};
  factory Grp.fromJson(Map j) => Grp(j['o'], j['n'], List<String>.from(j['m']));
}

class Msg {
  final String c, s, i;
  final String? t, img, aud;
  final Map<String, String> r;
  Msg(this.c, this.s, this.i, {this.t, this.img, this.aud, Map<String, String>? r}) : r = r ?? {};
  Map toJson() => {'c': c, 's': s, 'i': i, 't': t, 'g': img, 'u': aud, 'r': r};
  factory Msg.fromJson(Map j) => Msg(j['c'], j['s'], j['i'],
      t: j['t'], img: j['g'], aud: j['u'], r: Map<String, String>.from((j['r'] as Map?) ?? {}));
}

class RelayRec {
  final String postId, by;
  final String? note;
  final DateTime at;
  RelayRec(this.postId, this.by, this.note, this.at);
}

class Post {
  final String id, from;
  String? text, img, ip, ctxt;
  int? cms;
  bool im, srv;
  String kind;
  final DateTime at;
  Set<String> likes;
  String? rby, rnote; // بيانات الـ Relay لو الكارت ده إعادة نشر
  DateTime? rat;
  Post(this.id, this.from, {this.text, this.img, this.ip, this.im = false, this.srv = false, this.kind = 'post', this.cms, this.ctxt, DateTime? at, Set<String>? likes})
      : at = at ?? DateTime.now(),
        likes = likes ?? {};
  /// نسخة عرض فقط من المنشور الأصلي (نفس الاسم والمحتوى وتاريخ النشر الأصلي) مع بيانات من أعاد نشره
  Post relayCopy(RelayRec r) => Post(id, from, text: text, img: img, ip: ip, im: im, srv: srv, kind: kind, cms: cms, ctxt: ctxt, at: at, likes: likes)
    ..rby = r.by
    ..rnote = r.note
    ..rat = r.at;
  Color get color =>
      storyColors[(text ?? id).codeUnits.fold(0, (a, b) => a + b) % storyColors.length];
  Map toJson() => {
        'i': id,
        'f': from,
        't': text,
        'g': img,
        'm': im,
        'ip': ip,
        'kd': kind,
        'cm': cms,
        'ct': ctxt,
        'sv': srv,
        'a': at.millisecondsSinceEpoch,
        'l': likes.toList(),
      };
  factory Post.fromJson(Map j) => Post(j['i'], j['f'],
      text: j['t'],
      img: j['g'],
      im: j['m'] == true,
      ip: j['ip'],
      kind: (j['kd'] ?? 'post') as String,
      cms: j['cm'] as int?,
      ctxt: j['ct'] as String?,
      srv: j['sv'] == true,
      at: DateTime.fromMillisecondsSinceEpoch(j['a']),
      likes: Set<String>.from((j['l'] as List?) ?? []));
}

String ago(DateTime d) {
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'الآن';
  if (m < 60) return 'منذ $m د';
  if (m < 1440) return 'منذ ${m ~/ 60} س';
  return 'منذ ${m ~/ 1440} يوم';
}

class Story {
  final String from;
  final String? text, img, sid, st; // st = "لون.خط" لقصص النص المخصّصة
  final DateTime at;
  Story(this.from, {this.text, this.img, this.sid, this.st, DateTime? at}) : at = at ?? DateTime.now();
  (int, int)? get sty {
    final p = (st ?? '').split('.');
    if (p.length != 2) return null;
    final c = int.tryParse(p[0]), f = int.tryParse(p[1]);
    if (c == null || f == null) return null;
    return (c.clamp(0, kStoryBgs.length - 1), f.clamp(0, kStoryFonts.length - 1));
  }

  bool get live => DateTime.now().difference(at).inHours < 24;
  Color get color =>
      storyColors[(text ?? '').codeUnits.fold(0, (a, b) => a + b) % storyColors.length];
  Map toJson() => {'f': from, 't': text, 'i': img, 'x': sid, 'z': st, 'a': at.millisecondsSinceEpoch};
  factory Story.fromJson(Map j) =>
      Story(j['f'], text: j['t'], img: j['i'], sid: j['x'], st: j['z'], at: DateTime.fromMillisecondsSinceEpoch(j['a']));
}

class StoryView extends StatefulWidget {
  final List<Story> l;
  final String title;
  final void Function(Story)? onSeen;
  final bool Function(Story)? liked;
  final void Function(Story)? onLike;
  final String Function(Story)? stat;
  const StoryView(this.l, this.title, {this.onSeen, this.liked, this.onLike, this.stat, super.key});
  @override
  State<StoryView> createState() => _StoryViewState();
}

class _StoryViewState extends State<StoryView> {
  int i = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.l.isNotEmpty) widget.onSeen?.call(widget.l[0]);
    });
  }

  @override
  Widget build(BuildContext c) {
    final s0 = widget.l[i];
    Widget? bottom;
    if (widget.stat != null && s0.sid != null) {
      bottom = Text(widget.stat!(s0), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700));
    } else if (widget.onLike != null && s0.sid != null) {
      final liked = widget.liked?.call(s0) ?? false;
      bottom = IconButton(
        iconSize: 36,
        icon: SparkIcon(liked: liked, size: 36, off: Colors.white),
        onPressed: () {
          widget.onLike!(s0);
          setState(() {});
        },
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(widget.title)),
      body: Stack(children: [
        PageView(
          onPageChanged: (k) {
            setState(() => i = k);
            widget.onSeen?.call(widget.l[k]);
          },
          children: [
            for (final s in widget.l)
              GestureDetector(
                onTap: () => Navigator.pop(c),
                child: s.img != null
                    ? Center(child: Image.file(File(s.img!)))
                    : Container(
                        color: s.sty != null ? null : s.color,
                        decoration: s.sty == null
                            ? null
                            : BoxDecoration(
                                gradient: LinearGradient(
                                    colors: kStoryBgs[s.sty!.$1], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(24),
                        child: fw.Text(s.text!,
                            textAlign: TextAlign.center,
                            style: s.sty != null
                                ? storyTextStyle(s.sty!.$2)
                                : const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                      ),
              ),
          ],
        ),
        if (bottom != null)
          Positioned(left: 0, right: 0, bottom: 28, child: Center(child: bottom)),
      ]),
    );
  }
}

/// calls onSeen once when the child is first built (lazy lists build only what is near the screen)
class ViewMark extends StatefulWidget {
  final VoidCallback onSeen;
  final Widget child;
  const ViewMark({required this.onSeen, required this.child, super.key});
  @override
  State<ViewMark> createState() => _ViewMarkState();
}

class _ViewMarkState extends State<ViewMark> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onSeen();
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  String authMode = 'signup';
  bool authBusy = false, showPw = false;
  final pCtl = TextEditingController(), p2Ctl = TextEditingController();
  final uCtl = TextEditingController(), nCtl = TextEditingController(), input = TextEditingController(), kCtl = TextEditingController();
  Prof? me;
  String? tmpAv, cur;
  String view = 'feed';
  bool editing = false, on = false;
  final contacts = <String, Prof>{}, groups = <String, Grp>{};
  final who = <String, String>{}, found = <String, String>{};
  final peers = <String>{}, seen = <String>{};
  final fq = <String, List<Map>>{};
  final pending = <int, Map>{};
  final msgs = <Msg>[], stories = <Story>[];
  final certs = <String, Map>{};
  final tok = <String, String>{};
  final chain = <String, Future<void>>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cloud.onSession = () {
      save();
    };
    load();
    player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => playing = null);
    });
  }

  // ---------- storage ----------
  Future<File> get store async =>
      File('${(await getApplicationDocumentsDirectory()).path}/orx_data2.json');

  Future<void> load() async {
    try {
      final f = await store;
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString());
      setState(() {
        if (j['me'] != null) me = Prof.fromJson(j['me']);
        for (final e in (j['contacts'] as List)) {
          final p = Prof.fromJson(e);
          contacts[p.u] = p;
        }
        for (final e in (j['groups'] as List)) {
          final g = Grp.fromJson(e);
          groups[g.o] = g;
        }
        msgs.addAll((j['msgs'] as List).map((e) => Msg.fromJson(e)));
        for (final e in (j['certs'] as List? ?? [])) {
          certs[e['p']] = Map.from(e);
        }
        stories.addAll((j['stories'] as List).map((e) => Story.fromJson(e)).where((s) => s.live));
        following.addAll(List<String>.from((j['following'] as List?) ?? []));
        followers.addAll(List<String>.from((j['followers'] as List?) ?? []));
        myLikes.addAll(List<String>.from((j['myLikes'] as List?) ?? []));
        posts.addAll(((j['posts'] as List?) ?? []).map((e) => Post.fromJson(e)));
        for (final e in ((j['stats'] as Map?) ?? {}).entries) {
          stats[e.key] = List<int>.from(e.value);
        }
        chatNet = j['chatNet'] != false;
        isPrivate = j['priv'] == true;
        showStatus = j['showSt'] != false;
        blocked.addAll(List<String>.from((j['blocked'] as List?) ?? []));
        myStoryLikes.addAll(List<String>.from((j['myStoryLikes'] as List?) ?? []));
        viewed.addAll(List<String>.from((j['viewed'] as List?) ?? []));
        ringStyle = ((j['ring'] as num?)?.toInt() ?? 0).clamp(0, 3);
        onboarded = j['onb'] == true;
        backedUp
          ..clear()
          ..addAll(List<String>.from((j['bk'] as List?) ?? []));
        final ri = j['readIn'];
        if (ri is Map) {
          for (final e in ri.entries) {
            readIn[e.key.toString()] = (e.value as num).toInt();
          }
        } else if (me != null) {
          // أول تشغيل بعد التحديث: اعتبر كل الرسائل القديمة مقروءة
          for (final m in msgs) {
            if (m.s != me!.u) readIn[m.c] = (readIn[m.c] ?? 0) + 1;
          }
        }
        final cj = j['cloud'];
        if (cj is Map) {
          cloud.rt = cj['rt'] as String?;
          cloud.uid = cj['uid'] as String?;
          cavSrc = cj['avSrc'] as String?;
          cav = cj['av'] as String?;
          lastMsgId = (cj['last'] ?? 0) as int;
        }
      });
      if (me != null && me!.sd == null) {
        final sd = base64Encode(List.generate(32, (_) => Random.secure().nextInt(256)));
        final pk = await pubOf(sd);
        setState(() => me = Prof(me!.u, me!.n, a: me!.a, k: pk, sd: sd, bio: me!.bio));
        save();
      }
      if (me != null && !onboarded) WidgetsBinding.instance.addPostFrameCallback((_) => showOnboarding());
      initNet();
    } catch (_) {}
  }

  Future<void> save() async {
    try {
      await (await store).writeAsString(jsonEncode({
        'me': me?.toJson(),
        'contacts': contacts.values.map((p) => p.toJson()).toList(),
        'groups': groups.values.map((g) => g.toJson()).toList(),
        'certs': certs.values.toList(),
        'msgs': msgs.map((m) => m.toJson()).toList(),
        'stories': stories.where((s) => s.live).map((s) => s.toJson()).toList(),
        'following': following.toList(),
        'followers': followers.toList(),
        'myLikes': myLikes.toList(),
        'posts': posts.map((p) => p.toJson()).toList(),
        'stats': stats,
        'accent': accentIdx.value,
        'tmode': themeMode.value.index,
        'chatNet': chatNet,
        'priv': isPrivate,
        'showSt': showStatus,
        'blocked': blocked.toList(),
        'myStoryLikes': myStoryLikes.toList(),
        'viewed': viewed.toList(),
        'readIn': readIn,
        'ring': ringStyle,
        'bk': backedUp.toList(),
        'onb': onboarded,
        'lang': langCode.value,
        'cloud': {'rt': cloud.rt, 'uid': cloud.uid, 'avSrc': cavSrc, 'av': cav, 'last': lastMsgId},
      }));
    } catch (_) {}
  }

  Future<String> keep(String path) async {
    final d = await getApplicationDocumentsDirectory();
    final n = '${d.path}/my_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await File(path).copy(n);
    return n;
  }

  void snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Prof prof(String u) => u == me?.u ? me! : (contacts[u] ?? Prof(u, u));

  String chatTitle(String c) =>
      c.startsWith('g:') ? (groups[c.substring(2)]?.n ?? 'مجموعة') : prof(c.substring(2)).n;

  Widget av(String? path, {double r = 22, IconData icon = Icons.person_rounded}) {
    final ok = path != null && File(path).existsSync();
    return CircleAvatar(
        radius: r, backgroundImage: ok ? FileImage(File(path)) : null, child: ok ? null : Icon(icon));
  }

  // ---------- profile ----------
  Future<void> pickAv() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 400, imageQuality: 70);
    if (f == null) return;
    final k = await keep(f.path);
    setState(() => tmpAv = k);
  }

  // ---------- حساب بكلمة سر + نسخة مفتاح مشفّرة ----------
  String authErr(String e) {
    switch (e) {
      case 'net':
        return cloud.noNet;
      case 'taken':
        return 'الاسم ده محجوز لشخص تاني، اختار اسم مختلف';
      case 'weak':
        return 'كلمة السر ضعيفة، اكتب 6 حروف أو أكتر';
      case 'bad':
        return 'اسم المستخدم أو كلمة السر غلط';
      case 'confirm':
        return 'السيرفر لسه بيطلب تأكيد الإيميل. اقفل Confirm email من إعدادات Supabase';
      case 'disabled':
        return 'التسجيل بالإيميل متوقف. فعّل Email provider من إعدادات Supabase';
      default:
        return 'حصلت مشكلة ($e)، جرّب تاني';
    }
  }

  Future<SecretKey> pwKey(String pw, List<int> salt) =>
      Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 100000, bits: 256)
          .deriveKeyFromPassword(password: pw, nonce: salt);

  Future<String> backupSeed(String sd, String pw) async {
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final box = await aes.encrypt(utf8.encode(sd), secretKey: await pwKey(pw, salt));
    return base64Encode([...salt, ...box.concatenation()]);
  }

  Future<String?> restoreSeed(String blob, String pw) async {
    try {
      final b = base64Decode(blob);
      final box = SecretBox.fromConcatenation(b.sublist(16), nonceLength: 12, macLength: 16);
      return utf8.decode(await aes.decrypt(box, secretKey: await pwKey(pw, b.sublist(0, 16))));
    } catch (_) {
      return null;
    }
  }

  Future<bool> uploadBackup(String sd, String pw) async {
    final blob = await backupSeed(sd, pw);
    final r = await cloud.rest('POST', '/rest/v1/key_backups?on_conflict=uid',
        headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'}, body: {'uid': cloud.uid, 'blob': blob});
    return r.$1 >= 200 && r.$1 < 300;
  }

  Future<String?> askPassword(String title) async {
    final c = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, obscureText: true, decoration: fld(d, label: 'كلمة السر')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('تأكيد')),
        ],
      ),
    );
    return (r == null || r.isEmpty) ? null : r;
  }

  Future<void> doLogin() async {
    final u = uCtl.text.trim().toLowerCase(), pw = pCtl.text;
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u) || pw.isEmpty) return snack('اكتب اسم المستخدم وكلمة السر');
    setState(() => authBusy = true);
    try {
      final e = await cloud.signIn('$u@orx.app', pw);
      if (e != null) return snack(authErr(e));
      final rb = await cloud.rest('GET', '/rest/v1/key_backups?select=blob');
      String? sd;
      if (rb.$1 == 200 && rb.$2 is List && (rb.$2 as List).isNotEmpty) {
        sd = await restoreSeed(((rb.$2 as List).first as Map)['blob'] as String, pw);
      }
      if (sd == null) {
        cloud.at = null;
        cloud.rt = null;
        cloud.uid = null;
        return snack('مفيش نسخة مفتاح محفوظة للحساب ده، مينفعش يتفتح على الجهاز ده');
      }
      final rp = await cloud.rest('GET', '/rest/v1/profiles?u=eq.${Uri.encodeComponent(u)}&select=n,bio,pk,av,is_private,show_status');
      Map? row;
      if (rp.$1 == 200 && rp.$2 is List && (rp.$2 as List).isNotEmpty) row = (rp.$2 as List).first as Map;
      final pk = await pubOf(sd);
      String? avp;
      final rav = row?['av'] as String?;
      if (rav != null) {
        final b = await cloud.download(rav);
        if (b != null) {
          final d = await getApplicationDocumentsDirectory();
          avp = '${d.path}/my_${DateTime.now().millisecondsSinceEpoch}.jpg';
          await File(avp).writeAsBytes(b);
          cavSrc = avp;
          cav = rav;
        }
      }
      pCtl.clear();
      isPrivate = row?['is_private'] == true;
      showStatus = row?['show_status'] != false;
      setState(() => me = Prof(u, (row?['n'] ?? u) as String, a: avp, k: pk, sd: sd, bio: row?['bio'] as String?));
      save();
      xkp = null;
      initNet();
    } finally {
      if (mounted) setState(() => authBusy = false);
    }
  }

  Future<void> saveProfile() async {
    final u = uCtl.text.trim().toLowerCase(), n = nCtl.text.trim();
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u) || n.isEmpty) {
      return snack('اكتب اسمك، واسم مستخدم 3 حروف أو أكتر (إنجليزي/أرقام)');
    }
    final pw = pCtl.text;
    if (!editing) {
      if (pw.length < 6) return snack('كلمة السر لازم تكون 6 حروف أو أكتر');
      if (pw != p2Ctl.text) return snack('كلمتا السر مش متطابقتين');
    }
    if (!editing && await nameTaken(u)) {
      setState(() => nameState = 'taken');
      return snack('الاسم ده محجوز لشخص تاني، اختار اسم مختلف');
    }
    var sd = me?.sd;
    final kin = kCtl.text.trim();
    if (kin.isNotEmpty) {
      try {
        if (await pubOf(kin) != ownerPk) return snack('مفتاح المالك غلط');
        sd = kin;
      } catch (_) {
        return snack('مفتاح المالك غلط');
      }
    }
    sd ??= base64Encode(List.generate(32, (_) => Random.secure().nextInt(256)));
    final pk = await pubOf(sd);
    if (!editing) {
      setState(() => authBusy = true);
      final e = await cloud.signUp('$u@orx.app', pw);
      if (e != null) {
        setState(() {
          authBusy = false;
          if (e == 'taken') nameState = 'taken';
        });
        return snack(authErr(e));
      }
      if (!await uploadBackup(sd, pw)) snack('تحذير: ما اتحفظتش نسخة المفتاح، مش هتقدر تدخل من جهاز تاني');
      pCtl.clear();
      p2Ctl.clear();
    } else if (kin.isNotEmpty) {
      final pw2 = await askPassword('اكتب كلمة السر لتحديث نسخة المفتاح');
      if (pw2 == null) return;
      final e = await cloud.signIn('${me!.u}@orx.app', pw2);
      if (e != null) return snack(authErr(e));
      if (!await uploadBackup(sd, pw2)) snack('تعذر تحديث نسخة المفتاح');
    }
    kCtl.clear();
    setState(() {
      authBusy = false;
      me = Prof(u, n, a: tmpAv, k: pk, sd: sd, bio: bCtl.text.trim());
      editing = false;
    });
    save();
    xkp = null;
    initNet();
  }

  // ---------- keys, badges ----------
  final ed = Ed25519();

  Future<String> pubOf(String sd) async {
    final kp = await ed.newKeyPairFromSeed(base64Decode(sd));
    return base64Encode((await kp.extractPublicKey()).bytes);
  }

  Future<String> sign(String msg) async {
    final kp = await ed.newKeyPairFromSeed(base64Decode(me!.sd!));
    return base64Encode((await ed.sign(utf8.encode(msg), keyPair: kp)).bytes);
  }

  Future<bool> check(String msg, String sig, String pk) => ed.verify(utf8.encode(msg),
      signature: Signature(base64Decode(sig),
          publicKey: SimplePublicKey(base64Decode(pk), type: KeyPairType.ed25519)));

  bool get isOwner => me?.k == ownerPk;

  String? role(String u) {
    final k = prof(u).k;
    if (k == null) return null;
    if (k == ownerPk) return 'o';
    final c = certs[k];
    if (c != null && c['r'] == 'v' && c['u'] == u) return 'v';
    return autoV[u] == true ? 'v' : null;
  }

  Widget badge(String u, {double s = 16}) {
    final r = role(u);
    final plus = plusU[u] == true;
    if (r == null && !plus) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (r != null)
          Icon(Icons.verified, size: s, color: r == 'o' ? const Color(0xFFFFB300) : const Color(0xFF1E88E5)),
        if (plus) Icon(Icons.auto_awesome, size: s - 1, color: const Color(0xFFAB47BC)),
      ]),
    );
  }

  Widget nm(String u, String text, {TextStyle? st}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [Flexible(child: fw.Text(text, style: st, overflow: TextOverflow.ellipsis)), badge(u)]);

  Widget friendTag(String u) => (me != null && u != me!.u && following.contains(u) && followers.contains(u))
      ? Text('صديقك',
          style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.55)))
      : const SizedBox.shrink();

  Future<void> hello(String id) async {
    sendJ(id, {
      'k': 'p',
      'u': me!.u,
      'n': me!.n,
      'b': me!.bio,
      'pk': me!.k,
      'sg': await sign('${tok[id]}|${me!.u}')
    });
    if (me!.a != null) sendFile(id, {'k': 'f', 'w': 'a'}, me!.a!);
  }

  Future<void> mergeCerts(List l) async {
    var ch = false;
    for (final e in l) {
      try {
        final p = e['p'] as String, t = e['t'] as int;
        if (certs[p] != null && (certs[p]!['t'] as int) >= t) continue;
        if (await check('${e['r']}|${e['u']}|$p|$t', e['s'], ownerPk)) {
          certs[p] = Map.from(e);
          ch = true;
        }
      } catch (_) {}
    }
    if (ch) {
      setState(() {});
      save();
    }
  }

  void sendCerts(String id) {
    if (certs.isNotEmpty) sendJ(id, {'k': 'c', 'l': certs.values.toList()});
  }

  Future<void> requestVerify() async {
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('طلب توثيق'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('هيوصل الطلب لمالك التطبيق. اكتب سبب قصير (اختياري).'),
          const SizedBox(height: 12),
          TextField(controller: t, maxLength: 120, decoration: fld(c, hint: 'مثال: صانع محتوى / شركة')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرسال')),
        ],
      ),
    );
    final note = t.text.trim();
    t.dispose();
    if (ok != true) return;
    if (!netReady || !await cloud.ensure()) return snack('لازم تكون متصل بالإنترنت');
    final r = await cloud.rest('POST', '/rest/v1/verify_requests',
        headers: {'Prefer': 'return=minimal,resolution=ignore-duplicates'},
        body: {'u': me!.u, if (note.isNotEmpty) 'note': note});
    snack(r.$1 >= 200 && r.$1 < 300 ? 'تم إرسال طلب التوثيق' : 'تعذر إرسال الطلب');
  }

  void verifySheet() {
    var list = <Map>[];
    var loading = true, started = false;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(builder: (c, st) {
        Future<void> load() async {
          if (!await cloud.ensure()) return;
          final r = await cloud.rest('GET', '/rest/v1/verify_requests?select=*&order=created_at.asc&limit=100');
          if (r.$1 == 200 && r.$2 is List) {
            list = [for (final e in r.$2 as List) Map.from(e as Map)];
            loadInfo({for (final e in list) e['u'] as String});
          }
          if (mounted) st(() => loading = false);
        }

        Future<void> answer(String u, bool yes) async {
          if (yes) {
            if (contacts[u]?.k == null) await cloudProfile(u, fresh: true);
            if (contacts[u]?.k == null) return snack('تعذر تحميل بيانات الشخص');
            await setVerify(u, true);
          }
          await cloud.rest('DELETE', '/rest/v1/verify_requests?u=eq.${enc(u)}');
          await load();
        }

        if (!started) {
          started = true;
          load();
        }
        return SizedBox(
          height: MediaQuery.of(c).size.height * 0.7,
          child: Column(children: [
            const Text('طلبات التوثيق', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : (list.isEmpty
                      ? empty(Icons.verified_outlined, 'مفيش طلبات توثيق', 'الطلبات الجديدة هتظهر هنا')
                      : ListView(children: [
                          for (final e in list)
                            ListTile(
                              leading: pAv(e['u'] as String, r: 22),
                              title: nm(e['u'] as String, pName(e['u'] as String)),
                              subtitle: fw.Text('\u200e@${e['u']}${(e['note'] ?? '').toString().isEmpty ? '' : '\n${e['note']}'}'),
                              isThreeLine: (e['note'] ?? '').toString().isNotEmpty,
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                    tooltip: T('رفض'),
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => answer(e['u'] as String, false)),
                                IconButton(
                                    tooltip: T('توثيق'),
                                    icon: const Icon(Icons.verified_rounded, color: Color(0xFF3B9EFF)),
                                    onPressed: () => answer(e['u'] as String, true)),
                              ]),
                            ),
                        ])),
            ),
          ]),
        );
      }),
    );
  }

  Future<void> setVerify(String u, bool v) async {
    final k = contacts[u]?.k;
    if (k == null) return snack('الشخص ده لازم يتصل بيك الأول');
    final t = DateTime.now().millisecondsSinceEpoch, r = v ? 'v' : 'x';
    final e = {'p': k, 'u': u, 'r': r, 't': t, 's': await sign('$r|$u|$k|$t')};
    setState(() => certs[k] = e);
    save();
    for (final id in peers) {
      sendJ(id, {'k': 'c', 'l': [e]});
    }
    sendUser(u, {'k': 'c', 'l': [e]});
    if (netReady) srvInsert('certs', {'p': k, 'u': u, 'r': r, 't': t, 's': e['s']});
  }

  void contactMenu(String u) => showModalBottomSheet(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('الملف الشخصي'),
              onTap: () {
                Navigator.pop(c);
                openProf(u);
              },
            ),
            if (isOwner && role(u) != 'o')
              ListTile(
                leading: const Icon(Icons.verified),
                title: Text(role(u) == 'v' ? 'إلغاء التوثيق' : 'توثيق الحساب'),
                onTap: () {
                  Navigator.pop(c);
                  setVerify(u, role(u) != 'v');
                },
              ),
            ListTile(
              leading: const Icon(Icons.person_remove),
              title: const Text('حذف الجهة'),
              onTap: () {
                Navigator.pop(c);
                setState(() => contacts.remove(u));
                save();
              },
            ),
          ]),
        ),
      );

  void openPolicy() => Navigator.push(context, MaterialPageRoute(builder: (_) => const PolicyPage()));

  Widget setup() {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        title: editing ? const Text('تعديل الملف الشخصي') : logo(),
        leading: editing
            ? IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => editing = false))
            : null,
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
        if (!editing) ...[
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () {
                langCode.value = isEn ? 'ar' : 'en';
                save();
              },
              icon: const Icon(Icons.language),
              label: fw.Text(isEn ? 'العربية' : 'English'),
            ),
          ),
          const SizedBox(height: 8),
          Text('أهلاً بيك في ORX',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('دردشة بدون إنترنت مع الناس القريبين منك',
              textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 24),
        ],
        if (!editing)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'signup', label: Text('حساب جديد')),
                ButtonSegment(value: 'login', label: Text('تسجيل الدخول')),
              ],
              selected: {authMode},
              onSelectionChanged: (v) => setState(() {
                authMode = v.first;
                nameState = '';
              }),
            ),
          ),
        if (editing || authMode == 'signup') ...[
          Center(
            child: GestureDetector(
              onTap: pickAv,
              child: Stack(children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [cs.primary, cs.tertiary])),
                  child: av(tmpAv, r: 54, icon: Icons.add_a_photo),
                ),
                PositionedDirectional(
                  bottom: 2,
                  end: 2,
                  child: CircleAvatar(
                      radius: 16,
                      backgroundColor: cs.primary,
                      child: Icon(Icons.edit, size: 16, color: cs.onPrimary)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          TextField(controller: nCtl, decoration: fld(context, label: 'الاسم', icon: Icons.badge_outlined)),
          const SizedBox(height: 12),
        ],
        TextField(
            controller: uCtl,
            readOnly: editing,
            autocorrect: false,
            onChanged: (editing || authMode == 'login') ? null : onNameChanged,
            decoration: fld(context, label: 'اسم المستخدم', icon: Icons.alternate_email).copyWith(
                helperText: (editing || authMode == 'login')
                    ? null
                    : (nameState == 'ok'
                        ? T('الاسم متاح ✓')
                        : (nameState == 'checking'
                            ? T('بنتأكد من الاسم...')
                            : T('حروف إنجليزية وأرقام و _ فقط، ومينفعش تتغيّر بعد كده'))),
                errorText: (!editing && authMode == 'signup' && nameState == 'taken')
                    ? T('الاسم ده محجوز لشخص تاني، اختار اسم مختلف')
                    : null,
                suffixIcon: (!editing && authMode == 'signup' && nameState == 'ok')
                    ? const Icon(Icons.check_circle_rounded, color: Colors.green)
                    : null)),
        const SizedBox(height: 12),
        if (!editing) ...[
          TextField(
              controller: pCtl,
              obscureText: !showPw,
              autocorrect: false,
              decoration: fld(context, label: 'كلمة السر', icon: Icons.lock_outline_rounded).copyWith(
                  suffixIcon: IconButton(
                      icon: Icon(showPw ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      onPressed: () => setState(() => showPw = !showPw)))),
          const SizedBox(height: 12),
          if (authMode == 'signup') ...[
            TextField(
                controller: p2Ctl,
                obscureText: !showPw,
                autocorrect: false,
                decoration: fld(context, label: 'تأكيد كلمة السر', icon: Icons.lock_outline_rounded)),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('لو نسيت كلمة السر مفيش استرجاع للحساب، فاحفظها كويس',
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ),
            const SizedBox(height: 12),
          ],
        ],
        if (editing || authMode == 'signup') ...[
          TextField(
              controller: bCtl,
              maxLines: 3,
              maxLength: 120,
              decoration: fld(context, label: 'نبذة عنك', icon: Icons.short_text)),
          const SizedBox(height: 4),
          TextField(
              controller: kCtl,
              decoration: fld(context, label: 'مفتاح المالك (للمالك فقط)', icon: Icons.key_outlined)),
        ],
        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          onPressed: authBusy ? null : ((!editing && authMode == 'login') ? doLogin : saveProfile),
          child: authBusy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : Text(editing ? 'حفظ' : (authMode == 'login' ? 'دخول' : 'إنشاء حساب'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        if (!editing)
          TextButton(onPressed: openPolicy, child: const Text('بالمتابعة أنت توافق على سياسة الخصوصية')),
      ]),
    );
  }

  // ---------- connections ----------
  Future<void> start() async {
    await [
      Permission.location,
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
      Permission.nearbyWifiDevices,
    ].request();
    try {
      await Nearby().startAdvertising(me!.u, strat,
          onConnectionInitiated: init, onConnectionResult: res, onDisconnected: lost, serviceId: svc);
      await Nearby().startDiscovery(me!.u, strat,
          onEndpointFound: (id, n, s) => setState(() => found[id] = n),
          onEndpointLost: (id) => setState(() => found.remove(id)),
          serviceId: svc);
      setState(() => on = true);
    } catch (e) {
      snack('شغّل البلوتوث والموقع (GPS) وجرّب تاني');
    }
  }

  void connect(String id) => Nearby().requestConnection(me!.u, id,
      onConnectionInitiated: init, onConnectionResult: res, onDisconnected: lost);

  void lost(String id) {
    if (!mounted) return;
    setState(() {
      peers.remove(id);
      who.remove(id);
    });
  }

  Future<void> init(String id, ConnectionInfo i) async {
    tok[id] = i.authenticationToken;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: Text('اتصال مع @${i.endpointName}'),
        content: Text('رمز التأكيد: ${i.authenticationToken}\nلازم يكون نفس الرمز عند الطرف التاني'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('رفض')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('قبول')),
        ],
      ),
    );
    if (ok == true) {
      Nearby().acceptConnection(id, onPayLoadRecieved: got, onPayloadTransferUpdate: upd);
    } else {
      Nearby().rejectConnection(id);
    }
  }

  void res(String id, Status s) {
    if (s == Status.CONNECTED) {
      setState(() {
        peers.add(id);
        found.remove(id);
      });
      hello(id);
    } else {
      snack('تعذر الاتصال');
    }
  }

  // ---------- sending ----------
  Future<void> sendJ(String id, Map j) async {
    if (id.startsWith('net:')) return cloudSend(id.substring(4), j);
    await Nearby().sendBytesPayload(id, Uint8List.fromList(utf8.encode(jsonEncode(j))));
  }

  Future<void> sendFile(String id, Map h, String path) async {
    if (id.startsWith('net:')) return cloudFile(id.substring(4), h, path);
    await sendJ(id, h);
    Nearby().sendFilePayload(id, path);
  }

  Future<void> sendItem(String id, Msg m) async {
    final h = {'c': m.c.startsWith('g:') ? m.c : 'p', 's': m.s, 'i': m.i};
    if (m.aud != null) {
      await sendFile(id, {'k': 'f', 'w': 'm', 'x': 'a', ...h}, m.aud!);
    } else if (m.img != null) {
      await sendFile(id, {'k': 'f', 'w': 'm', ...h}, m.img!);
    } else {
      await sendJ(id, {'k': 'm', ...h, 't': m.t});
    }
  }

  List<String> targets(String c, {String? skip}) {
    final Set<String> ok;
    if (c.startsWith('g:')) {
      final g = groups[c.substring(2)];
      if (g == null) return [];
      ok = {...g.m, g.o};
    } else {
      ok = {c.substring(2)};
    }
    final by = <String, String>{};
    for (final e in who.entries) {
      if (peers.contains(e.key) && ok.contains(e.value) && e.value != me!.u && e.key != skip) {
        by[e.value] = e.key;
      }
    }
    if (netReady && chatNet) {
      for (final u in ok) {
        if (u != me!.u && !by.containsKey(u) && contacts.containsKey(u) && 'net:$u' != skip) {
          by[u] = 'net:$u';
        }
      }
    }
    return by.values.toList();
  }

  void post(String c, {String? t, String? img, String? aud}) {
    final m = Msg(c, me!.u, '${me!.u}${DateTime.now().microsecondsSinceEpoch}', t: t, img: img, aud: aud);
    final ts = targets(c);
    if (ts.isEmpty) snack('مفيش حد متصل من المحادثة دي دلوقتي');
    for (final id in ts) {
      sendItem(id, m);
    }
    seen.add(m.i);
    setState(() => msgs.add(m));
    save();
  }

  void sendText() {
    final t = input.text.trim();
    if (t.isEmpty || cur == null) return;
    post(cur!, t: t);
    input.clear();
  }

  Future<void> sendImg() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 70);
    if (f == null || cur == null) return;
    post(cur!, img: await keep(f.path));
  }

  void sendGroup(String id) {
    final g = groups[me!.u];
    if (g != null) sendJ(id, {'k': 'g', 'o': g.o, 'n': g.n, 'm': g.m});
  }

  // ---------- receiving ----------
  void q(String id, Future<void> Function() f) {
    chain[id] = (chain[id] ?? Future.value()).then((_) => f()).catchError((_) {});
  }

  void got(String id, Payload p) => q(id, () async {
        if (p.type == PayloadType.BYTES) {
          await onJson(id, jsonDecode(utf8.decode(p.bytes!)));
        } else if (p.type == PayloadType.FILE && p.uri != null) {
          final l = fq[id];
          pending[p.id] = {'u': p.uri!, 'h': (l != null && l.isNotEmpty) ? l.removeAt(0) : {}};
        }
      });

  Future<void> onJson(String id, Map j) async {
    final k = j['k'];
    if (k == 'p') {
      final u = j['u'] as String, pk = j['pk'] as String?;
      if (pk == null || !await check('${tok[id]}|$u', (j['sg'] ?? '') as String, pk)) return;
      final old = contacts[u];
      if (old?.k != null && old!.k != pk) {
        snack('تحذير: @$u بيستخدم مفتاح مختلف عن اللي نعرفه، اتجاهل');
        return;
      }
      who[id] = u;
      setState(() => contacts[u] = Prof(u, j['n'], a: old?.a, k: pk, bio: j['b'] as String?));
      save();
      sendCerts(id);
      if (groups[me!.u]?.m.contains(u) ?? false) sendGroup(id);
      for (final s in stories.where((s) => s.live && s.from == me!.u && s.sid == null)) {
        pushStory(id, s);
      }
      syncSocial(id, u);
      return;
    }
    final u = uOf(id);
    if (u == null) return;
    if (blocked.contains(u)) return;
    if (k == 'f') {
      (fq[id] ??= []).add(j);
    } else if (k == 'm') {
      recv(id, j, t: j['t']);
    } else if (k == 'c') {
      await mergeCerts(j['l']);
    } else if (k == 's') {
      if (j['ip'] != null) {
        final b = await cloud.download(j['ip'] as String);
        if (b != null) {
          final d = await getApplicationDocumentsDirectory();
          final pth = '${d.path}/sn_${DateTime.now().microsecondsSinceEpoch}.jpg';
          await File(pth).writeAsBytes(b);
          setState(() => stories.add(Story(u, img: pth)));
        }
      } else {
        setState(() => stories.add(Story(u, text: j['t'], st: j['z'] as String?)));
      }
      save();
    } else if (k == 'nf') {
      try {
        final b = await cloud.download(j['p'] as String);
        if (b == null) return;
        final plain = await aes.decrypt(SecretBox.fromConcatenation(b, nonceLength: 12, macLength: 16),
            secretKey: SecretKey(base64Decode(j['kk'] as String)));
        final h = Map.from(j['h'] as Map);
        final d = await getApplicationDocumentsDirectory();
        final path = '${d.path}/n_${DateTime.now().microsecondsSinceEpoch}.${h['x'] == 'a' ? 'm4a' : 'jpg'}';
        await File(path).writeAsBytes(plain);
        fileDone(id, h, path);
      } catch (_) {}
    } else if (k == 'fs') {
      setState(() {
        if (j['f'] == true) {
          followers.add(u);
        } else {
          followers.remove(u);
        }
      });
      save();
      sendJ(id, {'k': 'st', 'fr': followers.length, 'fg': following.length});
      if (j['f'] == true) {
        final mine = posts.where((x) => x.from == me!.u).toList()..sort((a, b) => b.at.compareTo(a.at));
        for (final x in mine.take(30)) {
          sendJ(id, postMeta(x));
        }
      }
    } else if (k == 'st') {
      setState(() => stats[u] = [(j['fr'] ?? 0) as int, (j['fg'] ?? 0) as int]);
      save();
    } else if (k == 'po' && j['f'] == u) {
      gotPost(id, u, j);
    } else if (k == 'pr') {
      final p = posts.where((x) => x.id == j['i'] && x.from == me!.u && x.img != null).firstOrNull;
      if (p != null) sendFile(id, {'k': 'f', 'w': 'p', 'i': p.id}, p.img!);
    } else if (k == 'pl') {
      final p = posts.where((x) => x.id == j['i'] && x.from == me!.u).firstOrNull;
      if (p != null) {
        setState(() {
          if (j['v'] == true) {
            p.likes.add(u);
          } else {
            p.likes.remove(u);
          }
        });
        save();
      }
    } else if (k == 'rx') {
      gotReact(id, u, j);
    } else if (k == 'g' && u == j['o']) {
      final m = List<String>.from(j['m']);
      setState(() {
        if (m.contains(me!.u)) {
          groups[u] = Grp(u, j['n'], m);
        } else {
          groups.remove(u);
        }
      });
      save();
    }
  }

  void recv(String id, Map h, {String? t, String? img, String? aud}) {
    final u = uOf(id);
    if (u == null) return;
    final cc = (h['c'] ?? 'p') as String;
    final s = cc.startsWith('g:') ? (h['s'] ?? u) as String : u;
    final i = (h['i'] ?? '$s${DateTime.now().microsecondsSinceEpoch}') as String;
    if (!seen.add(i)) return;
    String c = 'p:$u';
    if (cc.startsWith('g:')) {
      c = cc;
      final g = groups[cc.substring(2)];
      if (g == null) return;
      final ok = {...g.m, g.o};
      if (!ok.contains(s) || !ok.contains(u) || (s != u && u != g.o)) return;
      if (g.o == me!.u) {
        for (final t2 in targets(c, skip: id)) {
          if (who[t2] != s) sendItem(t2, Msg(c, s, i, t: t, img: img, aud: aud));
        }
      }
    }
    setState(() => msgs.add(Msg(c, s, i, t: t, img: img, aud: aud)));
    if (view == 'chat' && cur == c) markRead(c);
    save();
  }

  void upd(String id, PayloadTransferUpdate t) => q(id, () => upd2(id, t));

  Future<void> upd2(String id, PayloadTransferUpdate t) async {
    if (t.status != PayloadStatus.SUCCESS || !pending.containsKey(t.id)) return;
    final e = pending.remove(t.id)!;
    final h = e['h'] as Map;
    final d = await getApplicationDocumentsDirectory();
    final path = '${d.path}/${t.id}.${h['x'] == 'a' ? 'm4a' : 'jpg'}';
    await Nearby().copyFileAndDeleteOriginal(e['u'], path);
    final u = who[id];
    if (!mounted || u == null) return;
    if (h['w'] == 'a') {
      setState(() => contacts[u] = Prof(u, prof(u).n, a: path, k: prof(u).k, bio: prof(u).bio));
    } else if (h['w'] == 's') {
      setState(() => stories.add(Story(u, img: path)));
    } else if (h['w'] == 'p') {
      final p = posts.where((x) => x.id == h['i'] && x.from == u).firstOrNull;
      if (p != null) setState(() => p.img = path);
    } else if (h['w'] == 'm') {
      if (h['x'] == 'a') {
        recv(id, h, aud: path);
      } else {
        recv(id, h, img: path);
      }
    }
    save();
  }

  // ---------- groups ----------
  Future<void> newGroup() async {
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('اسم مجموعتك'),
        content: TextField(controller: t, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إنشاء')),
        ],
      ),
    );
    if (ok != true || t.text.trim().isEmpty) return;
    setState(() => groups[me!.u] = Grp(me!.u, t.text.trim(), []));
    save();
  }

  Future<void> manage() async {
    final g = groups[me!.u]!;
    final sel = {...g.m};
    final people = contacts.values.where((p) => p.u != me!.u).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, st) => AlertDialog(
          title: const Text('أعضاء المجموعة'),
          content: SizedBox(
            width: double.maxFinite,
            child: people.isEmpty
                ? const Text('اتصل بأشخاص الأول من "الأجهزة القريبة" وهيظهروا هنا')
                : ListView(shrinkWrap: true, children: [
                    for (final p in people)
                      CheckboxListTile(
                        value: sel.contains(p.u),
                        title: Text('${p.n} (@${p.u})'),
                        onChanged: (v) => st(() {
                          if (v == true) {
                            sel.add(p.u);
                          } else {
                            sel.remove(p.u);
                          }
                        }),
                      ),
                  ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final oldM = {...g.m};
    setState(() => g.m = sel.toList());
    for (final id in peers) {
      sendGroup(id);
    }
    for (final u in {...oldM, ...sel}) {
      if (!isNear(u)) sendUser(u, {'k': 'g', 'o': g.o, 'n': g.n, 'm': g.m});
    }
    save();
  }

  // ---------- stories ----------
  Future<void> pushStory(String id, Story s) async {
    if (s.img != null) {
      await sendFile(id, {'k': 'f', 'w': 's'}, s.img!);
    } else {
      await sendJ(id, {'k': 's', 't': s.text, if (s.st != null) 'z': s.st});
    }
  }

  void addStory() => showModalBottomSheet(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.text_fields),
              title: const Text('قصة نصية'),
              onTap: () {
                Navigator.pop(c);
                textStory();
              },
            ),
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text('قصة بصورة'),
              onTap: () {
                Navigator.pop(c);
                imgStory();
              },
            ),
          ]),
        ),
      );

  Future<void> publish(Story s) async {
    if (netReady && await cloud.ensure()) {
      final sid = '${me!.u}${DateTime.now().microsecondsSinceEpoch}';
      String? media;
      var ok = true;
      if (s.img != null) {
        media = 's/${cloud.uid}_${DateTime.now().microsecondsSinceEpoch}.jpg';
        ok = await cloud.upload(media, await File(s.img!).readAsBytes(), 'image/jpeg');
      }
      if (ok && await srvInsert('stories', {'id': sid, 'author': me!.u, 'body': s.text, 'media': media, if (s.st != null) 'style': s.st})) {
        setState(() => stories.add(Story(me!.u, text: s.text, img: s.img, sid: sid, st: s.st, at: s.at)));
        save();
        return;
      }
      snack('تعذر نشر القصة على الإنترنت، اتحفظت للقريبين منك');
    }
    for (final id in peers) {
      pushStory(id, s);
    }
    setState(() => stories.add(s));
    save();
  }

  Future<void> textStory() async {
    final r = await Navigator.push<(String, int, int)>(
        context, MaterialPageRoute(builder: (_) => const StoryComposerPage()));
    if (r == null || !mounted) return;
    publish(Story(me!.u, text: r.$1, st: '${r.$2}.${r.$3}'));
  }

  Future<void> imgStory() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 70);
    if (f == null) return;
    publish(Story(me!.u, img: await keep(f.path)));
  }

  Widget ringFrame(bool active, Widget child, ColorScheme cs) {
    final inner = Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(shape: BoxShape.circle, color: cs.surface),
      child: child,
    );
    if (ringStyle == 3) {
      return CustomPaint(
        painter: _DashRingPainter(active ? cs.primary : cs.outlineVariant),
        child: Padding(padding: const EdgeInsets.all(5), child: inner),
      );
    }
    List<Color>? cols;
    List<BoxShadow>? glow;
    if (active) {
      if (ringStyle == 1) {
        cols = const [Color(0xFF22D3EE), Color(0xFF7C3AED), Color(0xFFEC4899)];
        glow = [BoxShadow(color: const Color(0xFF7C3AED).withAlpha(120), blurRadius: 10)];
      } else if (ringStyle == 2) {
        cols = const [Color(0xFFFFD54F), Color(0xFFFF8F00), Color(0xFFFFD54F)];
      } else {
        cols = [cs.primary, cs.tertiary];
      }
    }
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: cols == null
            ? null
            : LinearGradient(colors: cols, begin: AlignmentDirectional.topEnd, end: AlignmentDirectional.bottomStart),
        border: active ? null : Border.all(color: cs.outlineVariant, width: 2),
        boxShadow: glow,
      ),
      child: inner,
    );
  }

  void ringSheet() => sheet('شكل الستوري', (c, st) {
        final cs = Theme.of(context).colorScheme;
        const names = ['كلاسيك', 'نيون', 'ذهبي', 'مقطّع'];
        return [
          Wrap(spacing: 18, runSpacing: 14, alignment: WrapAlignment.center, children: [
            for (var i = 0; i < names.length; i++)
              GestureDetector(
                onTap: () {
                  setState(() => ringStyle = i);
                  save();
                  st(() {});
                },
                child: Column(children: [
                  Builder(builder: (_) {
                    final keep = ringStyle;
                    ringStyle = i;
                    final w = ringFrame(true, const CircleAvatar(radius: 24, child: Icon(Icons.person_rounded)), cs);
                    ringStyle = keep;
                    return w;
                  }),
                  const SizedBox(height: 6),
                  Text(names[i], style: TextStyle(fontWeight: ringStyle == i ? FontWeight.w800 : FontWeight.w500)),
                  Icon(ringStyle == i ? Icons.check_circle : Icons.circle_outlined, size: 16, color: cs.primary),
                ]),
              ),
          ]),
        ];
      });

  Widget ring(String label, Widget child, VoidCallback onTap, bool active) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Column(children: [
          ringFrame(active, child, cs),
          const SizedBox(height: 4),
          SizedBox(
            width: 62,
            child: Text(label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
          ),
        ]),
      ),
    );
  }

  Widget storiesBar() {
    final by = <String, List<Story>>{};
    for (final s in stories.where((s) => s.live && !blocked.contains(s.from))) {
      (by[s.from] ??= []).add(s);
    }
    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        children: [
          ring('إضافة', const CircleAvatar(radius: 22, child: Icon(Icons.add_rounded)), addStory, false),
          for (final e in by.entries)
            ring(
              e.key == me!.u ? 'قصتي' : pName(e.key),
              pAv(e.key, r: 22),
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => StoryView(
                            e.value,
                            prof(e.key).n,
                            onSeen: (st) => markViewed('story', st.sid, e.key),
                            liked: (st) => st.sid != null && myStoryLikes.contains(st.sid),
                            onLike: e.key == me!.u ? null : (st) => toggleStoryLike(st),
                            stat: e.key == me!.u
                                ? (st) => '👁 ${sviews[st.sid] ?? 0}    ⚡ ${slikes[st.sid] ?? 0}'
                                : null,
                          ))),
              true,
            ),
        ],
      ),
    );
  }

  // ---------- screens ----------
  final sCtl = TextEditingController(), bCtl = TextEditingController();
  final following = <String>{}, followers = <String>{}, myLikes = <String>{};
  final pendingOut = <String>{}, reqIn = <String>{};
  final autoV = <String, bool>{};
  final plusU = <String, bool>{};
  // عدد الرسائل الواردة التي قرأها المستخدم في كل محادثة (لشارة غير المقروء)
  final readIn = <String, int>{};
  bool onboarded = false;
  // ---- ORX Relay ----
  final relayers = <String, Set<String>>{}; // postId -> اللي أعادوا نشره
  final relayRecs = <RelayRec>[];
  final relayOrig = <String, Post>{}; // منشورات أصلية اتجابت عشان تتعرض كـ Relay
  bool relayed(Post p) => relayers[p.id]?.contains(me!.u) ?? false;

  Post? findPost(String id) {
    for (final p in posts) {
      if (p.id == id) return p;
    }
    for (final p in explore) {
      if (p.id == id) return p;
    }
    return relayOrig[id];
  }

  List<Post> relayEntries(List<Post> base) {
    final inFeed = {for (final p in base) p.id};
    final out = <Post>[];
    final seen = <String>{};
    for (final r in relayRecs) {
      final byMe = r.by == me!.u;
      if (!(byMe || following.contains(r.by)) || blocked.contains(r.by)) continue;
      if (feedTab == 2 && !byMe && !followers.contains(r.by)) continue;
      final o = findPost(r.postId);
      if (o == null || blocked.contains(o.from) || o.kind != 'post') continue;
      if (inFeed.contains(o.id) && (r.note ?? '').isEmpty) continue; // الأصل ظاهر أصلاً
      if (!seen.add('${o.id}|${r.by}')) continue;
      out.add(o.relayCopy(r));
    }
    return out;
  }

  Future<void> loadRelays() async {
    if (!netReady || me == null || !await cloud.ensure()) return;
    final r = await cloud.rest('GET', '/rest/v1/post_relays?select=post_id,relayer,comment,created_at&order=created_at.desc&limit=500');
    if (r.$1 != 200 || r.$2 is! List || !mounted) return;
    final recs = <RelayRec>[];
    final map = <String, Set<String>>{};
    for (final e in r.$2 as List) {
      final m = e as Map;
      final id = m['post_id'] as String, by = m['relayer'] as String;
      recs.add(RelayRec(id, by, m['comment'] as String?, DateTime.tryParse('${m['created_at']}')?.toLocal() ?? DateTime.now()));
      map.putIfAbsent(id, () => {}).add(by);
    }
    // عدّادات المنشورات المعروضة اللي ما ظهرتش في آخر 500
    final shown = {...posts.where((p) => p.srv).map((p) => p.id), ...explore.map((p) => p.id)}
        .where((id) => !map.containsKey(id) && RegExp(r'^[A-Za-z0-9_]+$').hasMatch(id))
        .take(120)
        .toList();
    if (shown.isNotEmpty) {
      final c = await cloud.rest('GET', '/rest/v1/post_relays?post_id=in.(${shown.join(',')})&select=post_id,relayer&limit=2000');
      if (c.$1 == 200 && c.$2 is List) {
        for (final e in c.$2 as List) {
          map.putIfAbsent((e as Map)['post_id'] as String, () => {}).add(e['relayer'] as String);
        }
      }
    }
    // الأصول اللي مش عندنا (من ناس بتتابعهم أعادوا نشرها)
    final need = {
      for (final x in recs)
        if ((x.by == me!.u || following.contains(x.by)) && findPost(x.postId) == null && RegExp(r'^[A-Za-z0-9_]+$').hasMatch(x.postId)) x.postId,
    }.take(60).toList();
    if (need.isNotEmpty) {
      final o = await cloud.rest('GET', '/rest/v1/posts?id=in.(${need.join(',')})&kind=eq.post&select=*');
      if (o.$1 == 200 && o.$2 is List) {
        for (final row in o.$2 as List) {
          final po = rowToPost(Map.from(row as Map));
          if (po != null && !blocked.contains(po.from)) relayOrig[po.id] = po;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      relayRecs
        ..clear()
        ..addAll(recs);
      relayers
        ..clear()
        ..addAll(map);
    });
  }

  Future<void> doRelay(Post p, {String? note, VoidCallback? refresh}) async {
    final u = me!.u;
    if (relayed(p)) return;
    final n = (note ?? '').trim();
    setState(() => relayers.putIfAbsent(p.id, () => {}).add(u));
    refresh?.call();
    final r = await cloud.rest('POST', '/rest/v1/post_relays',
        headers: {'Prefer': 'return=minimal'}, body: {'post_id': p.id, 'relayer': u, if (n.isNotEmpty) 'comment': n});
    if (!mounted) return;
    if (r.$1 >= 200 && r.$1 < 300) {
      setState(() => relayRecs.insert(0, RelayRec(p.id, u, n.isEmpty ? null : n, DateTime.now())));
      refresh?.call();
      snack('تمت إعادة النشر لمتابعيك');
    } else if (r.$1 == 409) {
      snack('أعدت نشر هذا المنشور من قبل'); // موجود فعلاً على السيرفر، نخلّي العدّاد صحيح
    } else {
      setState(() => relayers[p.id]?.remove(u));
      refresh?.call();
      snack('تعذر إعادة النشر');
    }
  }

  Future<void> undoRelay(Post p, {VoidCallback? refresh}) async {
    final u = me!.u;
    final uid = cloud.uid;
    if (uid == null) return;
    final old = List<RelayRec>.of(relayRecs);
    setState(() {
      relayers[p.id]?.remove(u);
      relayRecs.removeWhere((x) => x.postId == p.id && x.by == u);
    });
    refresh?.call();
    final r = await cloud.rest('DELETE', '/rest/v1/post_relays?post_id=eq.${enc(p.id)}&relayer_uid=eq.$uid');
    if (!mounted) return;
    if (r.$1 >= 200 && r.$1 < 300) {
      snack('تم إلغاء Relay');
    } else {
      setState(() {
        relayers.putIfAbsent(p.id, () => {}).add(u);
        relayRecs
          ..clear()
          ..addAll(old);
      });
      refresh?.call();
      snack('تعذر إلغاء Relay');
    }
  }

  Future<void> relayThoughts(Post p, {VoidCallback? refresh}) async {
    final tc = TextEditingController();
    final t = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Relay with your thoughts'),
        content: TextField(
          controller: tc,
          autofocus: true,
          maxLength: 300,
          maxLines: 4,
          minLines: 2,
          decoration: InputDecoration(hintText: T('اكتب رأيك فوق المنشور...'), border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, tc.text.trim()), child: const Text('Relay')),
        ],
      ),
    );
    tc.dispose();
    if (t == null || !mounted) return;
    doRelay(p, note: t, refresh: refresh);
  }

  void relayMenu(Post p, {VoidCallback? refresh}) {
    if (!p.srv || p.kind != 'post') {
      snack('Relay متاح للمنشورات المنشورة على الإنترنت فقط');
      return;
    }
    if (p.from == me!.u) {
      snack('لا يمكنك عمل Relay لمنشورك');
      return;
    }
    if (pinfo[p.from]?['is_private'] == true) {
      snack('منشورات الحسابات الخاصة لا يمكن إعادة نشرها');
      return;
    }
    final mine = relayed(p);
    sheet('Relay', (c, st) => [
          if (mine)
            ListTile(
              leading: const Icon(Icons.undo_rounded),
              title: const Text('إلغاء Relay'),
              onTap: () {
                Navigator.pop(c);
                undoRelay(p, refresh: refresh);
              },
            )
          else ...[
            ListTile(
              leading: const Icon(Icons.repeat_rounded),
              title: const Text('Relay'),
              subtitle: const Text('إعادة نشر المنشور لمتابعيك'),
              onTap: () {
                Navigator.pop(c);
                doRelay(p, refresh: refresh);
              },
            ),
            ListTile(
              leading: const Icon(Icons.rate_review_outlined),
              title: const Text('Relay with your thoughts'),
              subtitle: const Text('أضف تعليقك فوق المنشور'),
              onTap: () {
                Navigator.pop(c);
                relayThoughts(p, refresh: refresh);
              },
            ),
          ],
        ]);
  }

  int ringStyle = 0; // شكل حلقة الستوري: 0 كلاسيك | 1 نيون | 2 ذهبي | 3 مقطّع
  final notifs = <Map<String, dynamic>>[];
  int notifUnread = 0;
  String? myCat; // تخصص حسابي الاحترافي (null = حساب شخصي)
  final pcat = <String, String>{};
  int proVisits = 0, proVisitors = 0, proVisitsAll = 0;
  bool emojiOpen = false;
  int incomingCount(String c) => msgs.where((m) => m.c == c && m.s != me!.u).length;
  int unreadOf(String c) {
    final n = incomingCount(c) - (readIn[c] ?? 0);
    return n < 0 ? 0 : n;
  }

  void markRead(String c) => readIn[c] = incomingCount(c);

  String chatStamp(String id) {
    if (id.length < 16) return '';
    final us = int.tryParse(id.substring(id.length - 16));
    if (us == null) return '';
    final d = DateTime.fromMicrosecondsSinceEpoch(us);
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (days <= 0) return msgTime(id);
    if (days == 1) return T('أمس');
    if (days < 7) return T(const ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'][d.weekday - 1]);
    return '${d.day}/${d.month}/${d.year % 100}';
  }

  static const _emojis = [
    '😀', '😂', '😍', '🥰', '😎', '🤔', '😢', '😡', '👍', '👎', '👏', '🙏', '🔥', '⚡', '❤️', '💯',
    '🎉', '😅', '🤝', '👋', '😉', '😴', '🤩', '😇', '🙌', '💪', '🥳', '😭', '😬', '🤗', '☕', '🌹',
  ];

  void addEmoji(String e) {
    final t = input.text;
    final sel = input.selection;
    final i = sel.isValid ? sel.start : t.length;
    final j = sel.isValid ? sel.end : t.length;
    input.text = t.replaceRange(i, j, e);
    input.selection = TextSelection.collapsed(offset: i + e.length);
    setState(() {});
  }

  Widget emojiPanel(ColorScheme cs) => Container(
        height: 190,
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 4),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? kNavyCard : cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: GridView.count(
          crossAxisCount: 8,
          padding: const EdgeInsets.all(8),
          children: [
            for (final e in _emojis)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => addEmoji(e),
                child: Center(child: fw.Text(e, style: const TextStyle(fontSize: 24))),
              ),
          ],
        ),
      );

  Widget chatTabs() {
    final cs = Theme.of(context).colorScheme;
    Widget tab(IconData i, String label, bool sel, VoidCallback f) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Material(
              color: sel ? cs.primary.withAlpha(40) : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: f,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(i, size: 20, color: sel ? cs.primary : cs.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Text(label,
                        style: TextStyle(
                            fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                            color: sel ? cs.primary : cs.onSurfaceVariant)),
                  ]),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Row(children: [
        tab(Icons.chat_bubble_outline_rounded, 'المحادثات', true, () {}),
        tab(Icons.groups_2_outlined, 'المجتمعات', false, openCommunities),
      ]),
    );
  }
  DateTime? plusUntil;
  bool get isPlus => me != null && plusU[me!.u] == true;
  bool plusBoost(Post p) => plusU[p.from] == true && DateTime.now().difference(p.at).inDays < 3;
  bool pushDone = false;
  String? pushToken;
  final pushSubs = <StreamSubscription>[];
  final pinfo = <String, Map>{};
  bool isPrivate = false, showStatus = true;
  String peopleTab = 'friends';
  final pSearch = TextEditingController();
  int hbTick = 0;
  final posts = <Post>[];
  final stats = <String, List<int>>{};
  final rec = AudioRecorder();
  final player = AudioPlayer();
  bool recording = false;
  int recSecs = 0;
  Timer? recTimer;
  String? playing, recPath;
  String profU = '', back = 'feed';
  static const reacts = ['👍', '❤️', '😂', '😮', '😢', '🙏'];

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    recTimer?.cancel();
    poll?.cancel();
    socialTimer?.cancel();
    backupTimer?.cancel();
    reelCtl.dispose();
    rec.dispose();
    player.dispose();
    super.dispose();
  }

  void openProfile() {
    uCtl.text = me!.u;
    nCtl.text = me!.n;
    tmpAv = me!.a;
    bCtl.text = me!.bio ?? '';
    setState(() => editing = true);
  }

  void goHome() => setState(() {
        view = 'home';
        cur = null;
      });

  Widget logo({double size = 22}) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: size * 0.3),
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(colors: [cs.primary, cs.tertiary]).createShader(r),
        child: Text('ORX',
            style: TextStyle(
                fontSize: size, fontWeight: FontWeight.w900, letterSpacing: size * 0.3, color: Colors.white)),
      ),
    );
  }

  Widget chatHead() {
    final c = cur!;
    const bold = TextStyle(fontWeight: FontWeight.w700, fontSize: 17);
    final isP = c.startsWith('p:');
    final online = isP && who.containsValue(c.substring(2));
    final title = isP ? nm(c.substring(2), chatTitle(c), st: bold) : fw.Text(chatTitle(c), style: bold);
    String? sub;
    if (online) {
      sub = 'متصل الآن';
    } else if (c.startsWith('g:')) {
      sub = '${(groups[c.substring(2)]?.m.length ?? 0) + 1} أعضاء';
    }
    final avatar = Stack(children: [
      av(isP ? prof(c.substring(2)).a : null, r: 19, icon: isP ? Icons.person_rounded : Icons.group_rounded),
      if (online)
        PositionedDirectional(
          bottom: 0,
          end: 0,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
              border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
            ),
          ),
        ),
    ]);
    return GestureDetector(
      onTap: isP ? () => openProf(c.substring(2)) : null,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        avatar,
        const SizedBox(width: 10),
        Flexible(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            title,
            if (sub != null)
              Text(sub,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: online ? Colors.green : Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      ]),
    );
  }

  void openProf(String u) {
    setState(() {
      if (view != 'profile') back = view;
      view = 'profile';
      profU = u;
    });
    fetchUser(u);
    if (u != me?.u && netReady) {
      cloud.rest('POST', '/rest/v1/rpc/record_profile_visit', body: {'p_u': u}).catchError((_) => (0, null));
    }
  }

  void goBack() => setState(() {
        if (view == 'profile' && back != 'profile') {
          view = back;
        } else {
          view = view == 'near' ? 'home' : 'feed';
          cur = null;
        }
      });

  Widget navBar() {
    final cs = Theme.of(context).colorScheme;
    // 0 الرئيسية (منشورات) | 1 اكتشف (ريلز) | 2 الأصدقاء | 3 حسابي
    final sel = view == 'feed' ? 0 : (view == 'reels' ? 1 : (view == 'people' ? 2 : (view == 'profile' ? 3 : -1)));
    final items = <List<Object>>[
      [Icons.home_outlined, Icons.home_rounded, 'الرئيسية'],
      [Icons.explore_outlined, Icons.explore_rounded, 'اكتشف'],
      [Icons.people_outline_rounded, Icons.people_rounded, 'الأصدقاء'],
      [Icons.person_outline_rounded, Icons.person_rounded, 'حسابي'],
    ];
    void go(int i) {
      HapticFeedback.selectionClick();
      setState(() {
        back = 'feed';
        if (i == 3) {
          view = 'profile';
          profU = me!.u;
        } else {
          view = const ['feed', 'reels', 'people'][i];
        }
      });
      if (i == 0 || i == 1) pullSocial();
      if (i == 2) openPeople('friends');
      if (i == 3) {
        fetchUser(me!.u);
        refreshStats();
      }
    }

    Widget item(int i) {
      final active = sel == i;
      final ic = items[i][0] as IconData;
      final sic = items[i][1] as IconData;
      final label = items[i][2] as String;
      final col = active ? cs.primary : cs.onSurfaceVariant;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          label: T(label),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => go(i),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(active ? sic : ic,
                  size: 23,
                  color: col,
                  shadows: active ? [Shadow(color: cs.primary.withOpacity(0.8), blurRadius: 12)] : null),
              const SizedBox(height: 2),
              Text(label,
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: col,
                      shadows: active ? [Shadow(color: cs.primary.withOpacity(0.6), blurRadius: 8)] : null)),
            ]),
          ),
        ),
      );
    }

    Widget plus() => Expanded(
          child: Center(
            child: GestureDetector(
              onTap: createMenu,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [cs.primary, Color.lerp(cs.primary, cs.tertiary, 0.6)!]),
                  boxShadow: [BoxShadow(color: cs.primary.withOpacity(0.6), blurRadius: 20, spreadRadius: 1)],
                ),
                child: Icon(Icons.add_rounded, color: Color.lerp(cs.onPrimary, Colors.black, 0.4), size: 28),
              ),
            ),
          ),
        );

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border.all(color: cs.primary.withOpacity(0.35)),
        boxShadow: [BoxShadow(color: cs.primary.withOpacity(0.18), blurRadius: 16, offset: const Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(children: [item(0), item(1), plus(), item(2), item(3)]),
        ),
      ),
    );
  }

  void createMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.add_photo_alternate_outlined),
            title: const Text('منشور جديد'),
            onTap: () {
              Navigator.pop(c);
              newPost();
            },
          ),
          ListTile(
            leading: const Icon(Icons.smart_display_outlined),
            title: const Text('ريل جديد'),
            onTap: () {
              Navigator.pop(c);
              newReel();
            },
          ),
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('قصة بصورة'),
            onTap: () {
              Navigator.pop(c);
              imgStory();
            },
          ),
          ListTile(
            leading: const Icon(Icons.text_fields_rounded),
            title: const Text('قصة بنص'),
            onTap: () {
              Navigator.pop(c);
              textStory();
            },
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    Localizations.localeOf(c);
    if (me == null || editing) return setup();
    final cs = Theme.of(c).colorScheme;
    final inChat = view == 'chat';
    final otherProf = view == 'profile' && profU != me!.u;
    final owner = inChat && cur == 'g:${me!.u}';
    final navy = Theme.of(c).brightness == Brightness.dark && (view == 'home' || inChat);
    return PopScope(
      canPop: view == 'feed',
      onPopInvokedWithResult: (d, _) {
        if (!d) goBack();
      },
      child: Scaffold(
        key: scKey,
        backgroundColor: navy ? kNavyBg : null,
        drawer: (inChat || otherProf) ? null : sideMenu(),
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: navy ? kNavyBg : cs.surface,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leading: inChat
              ? IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: goHome)
              : (otherProf
                  ? IconButton(icon: const Icon(Icons.arrow_back_rounded), onPressed: goBack)
                  : IconButton(
                      tooltip: T('القائمة'),
                      icon: const Icon(Icons.menu_rounded),
                      onPressed: () => scKey.currentState?.openDrawer())),
          title: inChat
              ? chatHead()
              : (otherProf
                  ? nm(profU, '\u200e@$profU', st: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))
                  : Row(mainAxisSize: MainAxisSize.min, children: [logo(), badge(me!.u)])),
          actions: [
            if (otherProf) userMenu(profU),
            if (inChat && cur!.startsWith('p:')) userMenu(cur!.substring(2)),
            if (!inChat && !otherProf && view != 'near')
              IconButton(
                  tooltip: T('الإشعارات'),
                  icon: Badge(
                      isLabelVisible: reqIn.isNotEmpty || notifUnread > 0,
                      label: fw.Text('${reqIn.length + notifUnread}'),
                      child: const Icon(Icons.notifications_none_rounded)),
                  onPressed: notifSheet),
            if (view == 'feed')
              IconButton(
                  tooltip: T('بحث'), icon: const Icon(Icons.search_rounded), onPressed: searchSheet),
            if (view == 'home')
              IconButton(
                  tooltip: T('بحث عن أجهزة قريبة'),
                  icon: const Icon(Icons.bluetooth_searching_rounded),
                  onPressed: () => setState(() => view = 'near')),
            if (view == 'home')
              IconButton(
                  tooltip: T('إضافة صديق'),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  onPressed: findFriend),
            if (owner)
              IconButton(
                  tooltip: T('أعضاء المجموعة'), icon: const Icon(Icons.group_add_outlined), onPressed: manage),
          ],
        ),
        body: view == 'home'
            ? home()
            : (view == 'people'
                ? peopleView()
                : (view == 'feed'
                ? feed()
                : (view == 'reels'
                    ? reelsView()
                    : (view == 'near' ? near() : (view == 'profile' ? profileView(profU) : chat()))))),
        floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
        floatingActionButton: (inChat || otherProf || view == 'home' || view == 'near')
            ? null
            : FloatingActionButton.small(
                heroTag: 'chats_fab',
                tooltip: T('المحادثات'),
                backgroundColor: cs.primaryContainer,
                foregroundColor: cs.onPrimaryContainer,
                onPressed: goHome,
                child: const Icon(Icons.chat_bubble_rounded)),
        bottomNavigationBar: (inChat || otherProf) ? null : navBar(),
      ),
    );
  }

  Widget empty(IconData i, String t, String s, {Widget? action}) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primaryContainer),
            child: Icon(i, size: 40, color: cs.onPrimaryContainer),
          ),
          const SizedBox(height: 16),
          Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(s, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          if (action != null) ...[const SizedBox(height: 16), action],
        ]),
      ),
    );
  }

  Widget tile(String c, String title, String? a, IconData i) {
    final cs = Theme.of(context).colorScheme;
    final card = Theme.of(context).brightness == Brightness.dark ? kNavyCard : cs.surfaceContainerLow;
    final unread = unreadOf(c);
    final last = msgs.where((m) => m.c == c).lastOrNull;
    final online = c.startsWith('p:') && who.containsValue(c.substring(2));
    const bold = TextStyle(fontWeight: FontWeight.w700, fontSize: 16);
    final sub = last == null
        ? T('ابدأ المحادثة')
        : '${last.s == me!.u ? (isEn ? 'You: ' : 'أنت: ') : ''}${last.t ?? (last.aud != null ? T('🎤 رسالة صوتية') : T('📷 صورة'))}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: card,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onLongPress: c.startsWith('p:') ? () => contactMenu(c.substring(2)) : null,
          onTap: () => setState(() {
            cur = c;
            view = 'chat';
            emojiOpen = false;
            markRead(c);
          }),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Stack(children: [
                av(a, r: 26, icon: i),
                if (online)
                  PositionedDirectional(
                    bottom: 0,
                    end: 0,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(color: card, width: 2.5),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  c.startsWith('p:') ? nm(c.substring(2), title, st: bold) : fw.Text(title, style: bold),
                  const SizedBox(height: 3),
                  fw.Text(sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
              ),
              if (last != null || unread > 0)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    if (last != null)
                      fw.Text(chatStamp(last.i),
                          style: TextStyle(fontSize: 11, color: unread > 0 ? cs.primary : cs.onSurfaceVariant)),
                    if (unread > 0)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        constraints: const BoxConstraints(minWidth: 22),
                        height: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(11)),
                        child: fw.Text(unread > 99 ? '99+' : '$unread',
                            style: TextStyle(color: cs.onPrimary, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget home() {
    final cs = Theme.of(context).colorScheme;
    final qs = sCtl.text.trim().toLowerCase();
    bool hit(String s) => qs.isEmpty || s.toLowerCase().contains(qs);
    final gl = groups.values.where((g) => hit(g.n)).toList();
    final pl = contacts.values.where((p) => p.u != me!.u && !blocked.contains(p.u) && (hit(p.n) || hit(p.u))).toList();
    return ListView(padding: const EdgeInsets.only(bottom: 12), children: [
      chatTabs(),
      storiesBar(),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: TextField(
          controller: sCtl,
          onChanged: (_) => setState(() {}),
          decoration: fld(context, hint: 'ابحث في المحادثات', icon: Icons.search_rounded).copyWith(
            suffixIcon: qs.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      sCtl.clear();
                      setState(() {});
                    }),
          ),
        ),
      ),
      if (qs.isEmpty || 'orx ai'.contains(qs)) aiTile(),
      if (groups[me!.u] == null && qs.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Material(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: newGroup,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  CircleAvatar(
                      radius: 24,
                      backgroundColor: cs.primary,
                      child: Icon(Icons.group_add_rounded, color: cs.onPrimary)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('إنشاء مجموعتي',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700, color: cs.onPrimaryContainer)),
                      const SizedBox(height: 2),
                      Text('أنت فقط اللي بتضيف الأعضاء', style: TextStyle(color: cs.onPrimaryContainer)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      for (final g in gl) tile('g:${g.o}', g.n, null, Icons.group_rounded),
      for (final p in pl) tile('p:${p.u}', p.n, p.a, Icons.person_rounded),
      if (gl.isEmpty && pl.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: empty(
            qs.isEmpty ? Icons.forum_outlined : Icons.search_off,
            qs.isEmpty ? 'مفيش محادثات لسه' : 'مفيش نتائج',
            qs.isEmpty ? 'دوّر على أجهزة قريبة منك وابدأ أول محادثة' : 'جرّب كلمة تانية',
            action: qs.isEmpty
                ? FilledButton.icon(
                    onPressed: () => setState(() => view = 'near'),
                    icon: const Icon(Icons.bluetooth_searching_rounded),
                    label: const Text('الأجهزة القريبة'))
                : null,
          ),
        ),
    ]);
  }

  Widget near() {
    final cs = Theme.of(context).colorScheme;
    Widget sec(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
        );
    Widget card(Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(color: cs.surfaceContainerLow, borderRadius: BorderRadius.circular(20), child: child),
        );
    const bold = TextStyle(fontWeight: FontWeight.w700);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: LinearGradient(
              colors: [cs.primary, cs.tertiary],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(on ? Icons.radar : Icons.bluetooth_searching_rounded, size: 36, color: cs.onPrimary),
          const SizedBox(height: 12),
          Text('الأجهزة القريبة',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cs.onPrimary)),
          const SizedBox(height: 4),
          Text('اتصل بأصحابك القريبين منك من غير إنترنت',
              style: TextStyle(color: cs.onPrimary.withAlpha(220))),
          const SizedBox(height: 16),
          if (on)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                  minHeight: 6, color: cs.onPrimary, backgroundColor: cs.onPrimary.withAlpha(60)),
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: cs.onPrimary, foregroundColor: cs.primary),
              onPressed: start,
              icon: const Icon(Icons.bluetooth_searching_rounded),
              label: const Text('ابدأ البحث'),
            ),
          if (on) ...[
            const SizedBox(height: 8),
            Text('جاري البحث عن أجهزة قريبة...', style: TextStyle(color: cs.onPrimary)),
          ],
        ]),
      ),
      if (who.isNotEmpty) ...[
        sec('متصل الآن'),
        for (final u in who.values)
          card(ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            leading: av(prof(u).a),
            title: nm(u, '${prof(u).n} (@$u)', st: bold),
            subtitle: const Text('متصل'),
            onTap: () => openProf(u),
            trailing: const Icon(Icons.check_circle, color: Colors.green),
          )),
      ],
      if (found.isNotEmpty) ...[
        sec('أجهزة متاحة'),
        for (final e in found.entries)
          card(ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            leading: const CircleAvatar(child: Icon(Icons.person_rounded)),
            title: Text('\u200e@${e.value}', style: bold),
            trailing: FilledButton.tonal(onPressed: () => connect(e.key), child: const Text('اتصال')),
          )),
      ],
      if (on && who.isEmpty && found.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: empty(Icons.wifi_tethering, 'مفيش أجهزة لسه', 'اتأكد إن التاني فاتح ORX وعامل بحث'),
        ),
    ]);
  }

  void openImg(String p) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
            body: Center(child: InteractiveViewer(child: Image.file(File(p)))),
          ),
        ),
      );

  // ---------- internet (Supabase) ----------
  final cloud = Cloud();
  final x25 = X25519();
  final aes = AesGcm.with256bits();
  SimpleKeyPair? xkp;
  final cprof = <String, Map>{}, avSeen = <String, String>{};
  final netRetry = <int, int>{};
  final outbox = <MapEntry<String, Map>>[];
  bool netReady = false, netBusy = false, netFatal = false, polling = false;
  String netMsg = '';
  String? cavSrc, cav;
  int lastMsgId = 0;
  Timer? poll;
  Timer? backupTimer;
  final backedUp = <String>{};
  bool backingUp = false, restoredOnce = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) {
      if (netReady) startNet();
    } else if (st == AppLifecycleState.paused) {
      poll?.cancel();
      socialTimer?.cancel();
      statsTimer?.cancel();
      backupTimer?.cancel();
    }
  }

  String? uOf(String id) => who[id] ?? (id.startsWith('net:') ? id.substring(4) : null);

  bool isNear(String u) => who.entries.any((e) => e.value == u && peers.contains(e.key));

  /// send to a user: Bluetooth/Wi-Fi Direct if nearby, otherwise through the internet
  void sendUser(String u, Map j) {
    for (final e in who.entries) {
      if (e.value == u && peers.contains(e.key)) {
        sendJ(e.key, j);
        return;
      }
    }
    if (netReady) cloudSend(u, j);
  }

  Future<SimpleKeyPair> xpair() async {
    if (xkp != null) return xkp!;
    final h = await Sha256().hash([...base64Decode(me!.sd!), ...utf8.encode('orx-x25519')]);
    return xkp = await x25.newKeyPairFromSeed(h.bytes);
  }

  Future<String> xpub() async => base64Encode((await (await xpair()).extractPublicKey()).bytes);

  Future<SecretKey> skey(String xk) async {
    final sh = await x25.sharedSecretKey(
        keyPair: await xpair(),
        remotePublicKey: SimplePublicKey(base64Decode(xk), type: KeyPairType.x25519));
    return Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(secretKey: sh, nonce: utf8.encode('orx-e2e'));
  }

  Future<String> encTo(String xk, List<int> d) async =>
      base64Encode((await aes.encrypt(d, secretKey: await skey(xk))).concatenation());

  Future<List<int>> decFrom(String xk, String b) async => aes.decrypt(
      SecretBox.fromConcatenation(base64Decode(b), nonceLength: 12, macLength: 16),
      secretKey: await skey(xk));

  Future<Map?> cloudProfile(String u, {bool fresh = false}) async {
    if (!fresh && cprof[u] != null) return cprof[u];
    if (!await cloud.ensure()) return null;
    final r = await cloud.rest('GET', '/rest/v1/profiles?u=eq.${Uri.encodeComponent(u)}&select=*');
    if (r.$1 != 200 || r.$2 is! List || (r.$2 as List).isEmpty) return null;
    final row = Map.from((r.$2 as List).first as Map);
    try {
      if (!await check('xk|$u|${row['xk']}', row['xs'] as String, row['pk'] as String)) return null;
    } catch (_) {
      return null;
    }
    final old = contacts[u];
    if (old?.k != null && old!.k != row['pk']) {
      snack('تحذير: @$u بيستخدم مفتاح مختلف عن اللي نعرفه');
      return null;
    }
    cprof[u] = row;
    var av = old?.a;
    final rav = row['av'] as String?;
    if (rav != null && avSeen[u] != rav) {
      final b = await cloud.download(rav);
      if (b != null) {
        final d = await getApplicationDocumentsDirectory();
        final pth = '${d.path}/av_${u}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await File(pth).writeAsBytes(b);
        av = pth;
        avSeen[u] = rav;
      }
    }
    if (mounted) {
      setState(() => contacts[u] = Prof(u, (row['n'] ?? u) as String, a: av, k: row['pk'] as String, bio: row['bio'] as String?));
    }
    save();
    return row;
  }

  Future<bool> registerCloud() async {
    netFatal = false;
    if (!await cloud.ensure()) {
      netMsg = cloud.err;
      if (cloud.dead) netFatal = true;
      return false;
    }
    final xk = await xpub();
    final xs = await sign('xk|${me!.u}|$xk');
    String? av;
    final loc = me!.a;
    if (loc != null && File(loc).existsSync()) {
      if (cavSrc == loc && cav != null) {
        av = cav;
      } else {
        final p = 'a/${cloud.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        if (await cloud.upload(p, await File(loc).readAsBytes(), 'image/jpeg')) {
          cavSrc = loc;
          cav = p;
          av = p;
        }
      }
    }
    final r = await cloud.rest('POST', '/rest/v1/profiles?on_conflict=u',
        headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'},
        body: {
          'u': me!.u,
          'n': me!.n,
          'bio': me!.bio,
          if (av != null) 'av': av,
          'pk': me!.k,
          'xk': xk,
          'xs': xs,
          'is_private': isPrivate,
          'show_status': showStatus
        });
    if (r.$1 == 200 || r.$1 == 201 || r.$1 == 204) {
      netMsg = '';
      return true;
    }
    if (r.$1 == 401 || r.$1 == 403 || r.$1 == 409) {
      netFatal = true;
      netMsg = 'اسم المستخدم @${me!.u} مستخدم على الإنترنت من حساب تاني. من المظهر اختار إعادة ضبط التطبيق وسجّل باسم تاني';
    } else {
      netMsg = r.$1 == -1 ? cloud.noNet : 'تعذر التسجيل على الإنترنت (${r.$1})';
    }
    return false;
  }

  Future<void> initNet() async {
    if (me == null || me!.sd == null || netBusy) return;
    netBusy = true;
    try {
      final ok = await registerCloud();
      if (!mounted) return;
      setState(() => netReady = ok);
      if (ok) {
        startNet();
        initPush();
        syncAllBlocks();
      } else {
        if (netMsg.isNotEmpty && netFatal) snack(netMsg);
        if (!netFatal) {
          Future.delayed(const Duration(seconds: 30), () {
            if (mounted && !netReady) initNet();
          });
        }
      }
    } finally {
      netBusy = false;
    }
  }

  void startNet() {
    poll?.cancel();
    poll = Timer.periodic(const Duration(seconds: 4), (_) => pollNet());
    pollNet();
    socialTimer?.cancel();
    socialTimer = Timer.periodic(const Duration(seconds: 45), (_) => pullSocial());
    statsTimer?.cancel();
    statsTimer = Timer.periodic(const Duration(seconds: 12), (_) => refreshStats());
    backupTimer?.cancel();
    backupTimer = Timer.periodic(const Duration(seconds: 30), (_) => backupChats());
    if (msgs.isEmpty && !restoredOnce) {
      restoredOnce = true;
      restoreChats();
    }
    pullSocial();
  }

  // ---- نسخة احتياطية مشفّرة للمحادثات النصية على Supabase (المفتاح مشتق من هويتك، السيرفر مش بيقدر يقراها) ----
  Future<SecretKey> bkKey() async {
    final h = await Sha256().hash([...base64Decode(me!.sd!), ...utf8.encode('orx-chat-backup')]);
    return SecretKey(h.bytes);
  }

  Future<Map?> bkDec(String b) async {
    try {
      final p = await aes.decrypt(SecretBox.fromConcatenation(base64Decode(b), nonceLength: 12, macLength: 16),
          secretKey: await bkKey());
      return jsonDecode(utf8.decode(p)) as Map;
    } catch (_) {
      return null;
    }
  }

  Future<void> backupChats() async {
    if (backingUp || me == null || me!.sd == null || !netReady) return;
    backingUp = true;
    try {
      if (!await cloud.ensure()) return;
      final todo = msgs
          .where((m) => (m.t ?? '').isNotEmpty && m.img == null && m.aud == null && !backedUp.contains(m.i))
          .take(100)
          .toList();
      if (todo.isEmpty) return;
      final key = await bkKey();
      final rows = <Map<String, dynamic>>[];
      for (final m in todo) {
        final box = await aes.encrypt(utf8.encode(jsonEncode({'c': m.c, 's': m.s, 'i': m.i, 't': m.t})), secretKey: key);
        rows.add({'mid': m.i, 'blob': base64Encode(box.concatenation())});
      }
      final r = await cloud.rest('POST', '/rest/v1/chat_backup?on_conflict=uid,mid',
          headers: {'Prefer': 'resolution=ignore-duplicates,return=minimal'}, body: rows);
      if (r.$1 >= 200 && r.$1 < 300) {
        backedUp.addAll(todo.map((m) => m.i));
        save();
      }
    } catch (_) {
    } finally {
      backingUp = false;
    }
  }

  int _msgTs(String id) => id.length < 16 ? -1 : (int.tryParse(id.substring(id.length - 16)) ?? -1);

  /// يرجع عدد الرسائل المسترجعة، أو -1 لو مفيش اتصال
  Future<int> restoreChats() async {
    if (me?.sd == null || !netReady || !await cloud.ensure()) return -1;
    final before = <String, int>{for (final m in msgs) m.c: unreadOf(m.c)};
    final have = msgs.map((m) => m.i).toSet();
    var added = 0, off = 0;
    while (true) {
      final r = await cloud.rest('GET', '/rest/v1/chat_backup?select=mid,blob&order=created_at.asc&limit=500&offset=$off');
      if (r.$1 != 200 || r.$2 is! List) break;
      final l = r.$2 as List;
      for (final e in l) {
        final m = Map.from(e as Map);
        final mid = m['mid'] as String;
        backedUp.add(mid);
        if (have.contains(mid)) continue;
        final j = await bkDec(m['blob'] as String);
        if (j == null) continue;
        msgs.add(Msg(j['c'] as String, j['s'] as String, j['i'] as String, t: j['t'] as String?));
        have.add(mid);
        added++;
      }
      if (l.length < 500) break;
      off += 500;
    }
    if (added > 0 && mounted) {
      if (msgs.every((m) => _msgTs(m.i) > 0)) {
        final sorted = [...msgs]..sort((a, b) => _msgTs(a.i).compareTo(_msgTs(b.i)));
        msgs
          ..clear()
          ..addAll(sorted);
      }
      setState(() {
        for (final c in msgs.map((m) => m.c).toSet()) {
          readIn[c] = incomingCount(c) - (before[c] ?? 0);
        }
      });
      save();
    }
    return added;
  }

  Future<void> restoreChatsUi() async {
    snack('جارٍ استرجاع المحادثات...');
    final n = await restoreChats();
    if (!mounted) return;
    snack(n < 0 ? 'تعذر الاتصال، جرّب لاحقاً' : (n == 0 ? 'لا توجد رسائل جديدة للاسترجاع' : 'تم استرجاع $n رسالة'));
  }

  Future<void> cloudSend(String u, Map j) async {
    final p = await cloudProfile(u);
    if (p == null) {
      if (!await cloud.ensure()) {
        if (outbox.length < 200) outbox.add(MapEntry(u, j));
      } else {
        snack('@$u مش متاح على الإنترنت');
      }
      return;
    }
    try {
      final body = await encTo(p['xk'] as String, utf8.encode(jsonEncode(j)));
      final r = await cloud.rest('POST', '/rest/v1/msgs',
          headers: {'Prefer': 'return=minimal'},
          body: {'from_u': me!.u, 'to_uid': p['uid'], 'body': body});
      if ((r.$1 == -1 || r.$1 >= 500) && outbox.length < 200) outbox.add(MapEntry(u, j));
    } catch (_) {}
  }

  Future<void> cloudFile(String u, Map h, String path) async {
    final p = await cloudProfile(u);
    if (p == null || !File(path).existsSync()) return;
    final key = await aes.newSecretKey();
    final box = await aes.encrypt(await File(path).readAsBytes(), secretKey: key);
    final name = 'm/${cloud.uid}_${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 30)}';
    if (!await cloud.upload(name, box.concatenation(), 'application/octet-stream')) {
      snack('تعذر رفع الملف');
      return;
    }
    await cloudSend(u, {'k': 'nf', 'h': h, 'p': name, 'kk': base64Encode(await key.extractBytes())});
  }

  void fileDone(String id, Map h, String path) {
    final u = uOf(id);
    if (!mounted || u == null) return;
    if (h['w'] == 'a') {
      setState(() => contacts[u] = Prof(u, prof(u).n, a: path, k: prof(u).k, bio: prof(u).bio));
    } else if (h['w'] == 's') {
      setState(() => stories.add(Story(u, img: path)));
    } else if (h['w'] == 'p') {
      final p = posts.where((x) => x.id == h['i'] && x.from == u).firstOrNull;
      if (p != null) setState(() => p.img = path);
    } else if (h['w'] == 'm') {
      if (h['x'] == 'a') {
        recv(id, h, aud: path);
      } else {
        recv(id, h, img: path);
      }
    }
    save();
  }

  Future<bool> handleNet(Map row) async {
    final fu = row['from_u'] as String;
    if (blocked.contains(fu)) return true;
    final p = await cloudProfile(fu);
    if (p == null) return false;
    try {
      final plain = utf8.decode(await decFrom(p['xk'] as String, row['body'] as String));
      final j = jsonDecode(plain) as Map;
      final id = 'net:$fu';
      q(id, () => onJson(id, j));
    } catch (_) {}
    return true;
  }

  Future<void> pollNet() async {
    if (polling || !netReady || me == null) return;
    polling = true;
    try {
      if (!await cloud.ensure()) return;
      if (++hbTick % 15 == 1) heartbeat();
      if (outbox.isNotEmpty) {
        final l = List<MapEntry<String, Map>>.of(outbox);
        outbox.clear();
        for (final e in l) {
          await cloudSend(e.key, e.value);
        }
      }
      final r = await cloud.rest(
          'GET', '/rest/v1/msgs?to_uid=eq.${cloud.uid}&id=gt.$lastMsgId&order=id.asc&limit=100');
      if (r.$1 == 200 && r.$2 is List) {
        final rows = r.$2 as List;
        for (final row in rows) {
          final m = Map.from(row as Map);
          final rid = m['id'] as int;
          if (!await handleNet(m)) {
            final n = (netRetry[rid] ?? 0) + 1;
            netRetry[rid] = n;
            if (n < 4) break;
          }
          lastMsgId = rid;
        }
        if (rows.isNotEmpty) save();
      }
    } catch (_) {
    } finally {
      polling = false;
    }
  }

  Future<String> probe() async {
    final b = StringBuffer();
    for (final h in ['google.com', 'supabase.co', Uri.parse(sbUrl).host]) {
      try {
        final r = await InternetAddress.lookup(h).timeout(const Duration(seconds: 8));
        b.writeln('DNS $h: OK ${r.isNotEmpty ? r.first.address : ''}');
      } catch (e) {
        b.writeln('DNS $h: FAIL $e');
      }
    }
    final r = await cloud.rest('GET', '/auth/v1/health', auth: false);
    b.writeln('HTTP health: ${r.$1} ${r.$1 == -1 ? cloud.lastEx : ''}');
    b.writeln('');
    b.writeln('state: ${cloud.err}');
    return b.toString();
  }

  void netDiag() => showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('فحص الاتصال'),
          content: SingleChildScrollView(
            child: FutureBuilder<String>(
              future: probe(),
              builder: (c, snap) => SelectableText(snap.data ?? '...', textDirection: TextDirection.ltr),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                initNet();
              },
              child: const Text('إعادة المحاولة'),
            ),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('إغلاق')),
          ],
        ),
      );

  Future<void> findFriend() async {
    if (!netReady) return snack(netMsg.isEmpty ? 'الإنترنت لسه بيتجهز، جرّب بعد ثواني' : netMsg);
    final t = TextEditingController();
    var res = <Map>[];
    var busy = false;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, st) {
          Future<void> go() async {
            final q0 = t.text.trim().toLowerCase().replaceAll('@', '');
            if (q0.length < 2) return;
            st(() => busy = true);
            final r = await cloud.rest('GET',
                '/rest/v1/profiles?u=ilike.${Uri.encodeComponent('$q0*')}&select=u,n&limit=20');
            st(() {
              busy = false;
              res = (r.$1 == 200 && r.$2 is List) ? [for (final e in (r.$2 as List)) Map.from(e as Map)] : <Map>[];
            });
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('إضافة صديق', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextField(
                controller: t,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => go(),
                decoration: fld(c, hint: 'ابحث باسم المستخدم', icon: Icons.search_rounded),
              ),
              if (busy) const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final e in res)
                    if (e['u'] != me!.u)
                      ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.person_rounded)),
                        title: Text((e['n'] ?? '') as String),
                        subtitle: Text('\u200e@${e['u']}'),
                        trailing: const Icon(Icons.add_rounded),
                        onTap: () async {
                          Navigator.pop(c);
                          final u = e['u'] as String;
                          final p = await cloudProfile(u, fresh: true);
                          if (p == null) {
                            snack('تعذر إضافة @$u');
                          } else {
                            openProf(u);
                          }
                        },
                      ),
                ]),
              ),
            ]),
          );
        },
      ),
    );
  }

  // ---------- internet: public posts, reels, stories ----------
  final explore = <Post>[], reelsList = <Post>[];
  final userPosts = <String, List<Post>>{};
  final scKey = GlobalKey<ScaffoldState>();
  final blocked = <String>{}, myStoryLikes = <String>{}, viewed = <String>{};
  final vcount = <String, int>{}, sviews = <String, int>{}, slikes = <String, int>{};
  final viewQueue = <Map>[];
  Timer? viewTimer, nameTimer;
  String nameState = '';
  final ccount = <String, int>{};
  bool certsPushed = false;
  bool chatNet = true, uploading = false, socialBusy = false;
  int feedTab = 0; // 0 لك، 1 أتابعهم، 2 الأصدقاء
  bool get exploreTab => feedTab == 0;
  int reelIdx = 0;
  PageController reelCtl = PageController();
  Timer? socialTimer, statsTimer;

  String pubUrl(String p) => '$sbUrl/storage/v1/object/public/orx/$p';

  Future<bool> srvInsert(String table, Map row) async {
    final r = await cloud.rest('POST', '/rest/v1/$table', headers: {'Prefer': 'return=minimal'}, body: row);
    return r.$1 == 201;
  }

  Post? rowToPost(Map r) {
    try {
      final kind = (r['kind'] ?? 'post') as String;
      final media = r['media'] as String?;
      return Post(r['id'] as String, r['author'] as String,
          text: r['body'] as String?,
          ip: media,
          kind: kind,
          cms: (r['cover_ms'] as num?)?.toInt(),
          ctxt: r['cover_text'] as String?,
          srv: true,
          im: kind == 'post' && media != null,
          at: DateTime.parse(r['created_at'] as String).toLocal());
    } catch (_) {
      return null;
    }
  }

  void mergePost(Post p) {
    final ex = posts.where((x) => x.id == p.id).firstOrNull;
    if (ex == null) {
      posts.add(p);
    } else {
      ex.srv = true;
      ex.ip = p.ip;
      ex.cms = p.cms;
      ex.ctxt = p.ctxt;
    }
  }

  Future<void> syncLikes(List<Post> l) async {
    if (l.isEmpty) return;
    final ids = {for (final p in l) p.id}.toList();
    final rcm = await cloud.rest('GET', '/rest/v1/comments?post_id=in.(${ids.join(',')})&select=post_id&limit=5000');
    if (rcm.$1 == 200 && rcm.$2 is List) {
      final cm = <String, int>{};
      for (final e in (rcm.$2 as List)) {
        final k = e['post_id'] as String;
        cm[k] = (cm[k] ?? 0) + 1;
      }
      for (final p in l) {
        ccount[p.id] = cm[p.id] ?? 0;
      }
    }
    final r = await cloud.rest('GET', '/rest/v1/likes?post_id=in.(${ids.join(',')})&select=post_id,u&limit=5000');
    if (r.$1 != 200 || r.$2 is! List) return;
    final m = <String, Set<String>>{};
    for (final e in (r.$2 as List)) {
      (m[e['post_id'] as String] ??= {}).add(e['u'] as String);
    }
    for (final p in l) {
      p.likes = m[p.id] ?? <String>{};
      if (p.likes.contains(me!.u)) {
        myLikes.add(p.id);
      } else {
        myLikes.remove(p.id);
      }
    }
  }

  Future<void> pullSocial() async {
    if (!netReady || me == null || socialBusy) return;
    socialBusy = true;
    try {
      if (!await cloud.ensure()) return;
      await syncFollows();
      bool mf(String a) => a == me!.u || following.contains(a);
      final r = await cloud.rest('GET', '/rest/v1/posts?select=*&kind=eq.post&order=created_at.desc&limit=80');
      final rr = await cloud.rest('GET', '/rest/v1/posts?select=*&kind=eq.reel&order=created_at.desc&limit=30');
      if (r.$1 == 200 && r.$2 is List) {
        final rows = r.$2 as List;
        final ex = <Post>[];
        final ids = <String>{};
        DateTime oldest = DateTime.fromMillisecondsSinceEpoch(0);
        for (final row in rows) {
          final p = rowToPost(Map.from(row as Map));
          if (p == null || blocked.contains(p.from)) continue;
          ids.add(p.id);
          oldest = p.at;
          if (mf(p.from)) {
            mergePost(p);
          } else {
            ex.add(p);
          }
        }
        if (rows.length < 80) oldest = DateTime.fromMillisecondsSinceEpoch(0);
        posts.removeWhere((p) => p.srv && p.kind == 'post' && !ids.contains(p.id) && !p.at.isBefore(oldest));
        explore
          ..clear()
          ..addAll(ex);
      }
      if (rr.$1 == 200 && rr.$2 is List) {
        final l = <Post>[];
        for (final row in rr.$2 as List) {
          final p = rowToPost(Map.from(row as Map));
          if (p != null && !blocked.contains(p.from)) l.add(p);
        }
        reelsList
          ..clear()
          ..addAll(l);
      }
      loadInfo({for (final p in [...posts, ...explore, ...reelsList]) p.from});
      pullOwnerStats();
      await syncLikes(<Post>[...posts.where((p) => p.srv), ...explore, ...reelsList]);
      await loadRelays();

      final since = DateTime.now().toUtc().subtract(const Duration(hours: 24)).toIso8601String();
      final rs = await cloud.rest('GET',
          '/rest/v1/stories?select=*&created_at=gt.${Uri.encodeComponent(since)}&order=created_at.asc&limit=100');
      if (rs.$1 == 200 && rs.$2 is List) {
        final dir = await getApplicationDocumentsDirectory();
        final todo = <Map>[];
        for (final row in rs.$2 as List) {
          final m = Map.from(row as Map);
          final a = m['author'] as String;
          final sid = m['id'] as String;
          if (!mf(a) || blocked.contains(a) || stories.any((s) => s.sid == sid)) continue;
          todo.add(m);
        }
        final got = await Future.wait(todo.map((m) async {
          final media = m['media'] as String?;
          if (media == null) return (m, null as String?, true);
          final b = await cloud.download(media);
          if (b == null) return (m, null as String?, false);
          final pth = '${dir.path}/st_${m['id']}.jpg';
          await File(pth).writeAsBytes(b);
          return (m, pth, true);
        }));
        for (final g in got) {
          if (!g.$3) continue;
          final m = g.$1;
          if (stories.any((s) => s.sid == m['id'])) continue;
          stories.add(Story(m['author'] as String,
              text: m['body'] as String?,
              st: m['style'] as String?,
              img: g.$2,
              sid: m['id'] as String,
              at: DateTime.parse(m['created_at'] as String).toLocal()));
        }
        stories.removeWhere((s) => !s.live);
      }
      if (isOwner && !certsPushed && certs.isNotEmpty) {
        final rp = await cloud.rest('POST', '/rest/v1/certs',
            headers: {'Prefer': 'return=minimal,resolution=ignore-duplicates'}, body: certs.values.toList());
        if (rp.$1 >= 200 && rp.$1 < 300) certsPushed = true;
      }
      final rc = await cloud.rest('GET', '/rest/v1/certs?select=*&order=t.desc&limit=500');
      if (rc.$1 == 200 && rc.$2 is List) await mergeCerts(rc.$2 as List);
      await pullOwnerStats();
      if (mounted) setState(() {});
      save();
    } catch (_) {
    } finally {
      socialBusy = false;
    }
  }

  Future<void> fetchUser(String u) async {
    if (!netReady || !await cloud.ensure()) return;
    loadCounts(u);
    loadInfo([u]);
    final r = await cloud.rest(
        'GET', '/rest/v1/posts?select=*&author=eq.${Uri.encodeComponent(u)}&order=created_at.desc&limit=60');
    if (r.$1 != 200 || r.$2 is! List) return;
    final l = <Post>[];
    for (final row in r.$2 as List) {
      final p = rowToPost(Map.from(row as Map));
      if (p != null && !blocked.contains(p.from)) l.add(p);
    }
    await syncLikes(l);
    if (mounted) setState(() => userPosts[u] = l);
  }

  void openReels(Post x) {
    var i = reelsList.indexWhere((p) => p.id == x.id);
    if (i < 0) {
      reelsList.insert(0, x);
      i = 0;
    }
    reelCtl.dispose();
    reelCtl = PageController(initialPage: i);
    setState(() {
      reelIdx = i;
      view = 'reels';
    });
  }

  Future<void> newReel() async {
    if (!netReady) return snack(netMsg.isEmpty ? 'الإنترنت لسه بيتجهز، جرّب بعد ثواني' : netMsg);
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.videocam_outlined),
            title: const Text('تصوير فيديو'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.video_library_outlined),
            title: const Text('من المعرض'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (src == null) return;
    final f = await ImagePicker().pickVideo(source: src, maxDuration: const Duration(seconds: 60));
    if (f == null) return;
    final file = File(f.path);
    if (await file.length() > 45 * 1024 * 1024) return snack('الفيديو كبير، الحد الأقصى 45 ميجا');
    if (!mounted) return;
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('ريل جديد'),
        content: TextField(controller: t, maxLength: 200, decoration: InputDecoration(hintText: T('اكتب تعليق...'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('نشر')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => uploading = true);
    try {
      if (!await cloud.ensure()) return;
      final id = '${me!.u}${DateTime.now().microsecondsSinceEpoch}';
      final path = 'r/${cloud.uid}_${DateTime.now().microsecondsSinceEpoch}.mp4';
      if (!await cloud.uploadFile(path, file, 'video/mp4')) return snack('تعذر رفع الفيديو');
      final body = t.text.trim();
      if (await srvInsert('posts', {'id': id, 'author': me!.u, 'kind': 'reel', 'body': body.isEmpty ? null : body, 'media': path})) {
        snack('تم نشر الريل');
        await pullSocial();
      } else {
        snack('تعذر نشر الريل');
      }
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> editCover(Post p) async {
    final r = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      builder: (c) => CoverEditor(pubUrl(p.ip ?? ''), p.cms ?? 500, p.ctxt ?? ''),
    );
    if (r == null) return;
    final res = await cloud.rest('PATCH', '/rest/v1/posts?id=eq.${Uri.encodeComponent(p.id)}',
        headers: {'Prefer': 'return=minimal'},
        body: {'cover_ms': r.$1, 'cover_text': r.$2.isEmpty ? null : r.$2});
    if (res.$1 == 204 || res.$1 == 200) {
      setState(() {
        p.cms = r.$1;
        p.ctxt = r.$2.isEmpty ? null : r.$2;
      });
      save();
      snack('تم تحديث الغلاف');
    } else {
      snack('تعذر تحديث الغلاف');
    }
  }

  Widget reelPage(Post p, bool active) {
    final pr = prof(p.from);
    final liked = myLikes.contains(p.id);
    final isFol = following.contains(p.from);
    final cap = (p.text ?? '').trim();
    const white = TextStyle(color: Colors.white, fontWeight: FontWeight.w600);
    return Container(
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        ReelPlayer(pubUrl(p.ip ?? ''), active && view == 'reels', key: ValueKey(p.id)),
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.center,
                  colors: [Color(0xB3000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          start: 16,
          end: 84,
          bottom: 24,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(
              onTap: () => openProf(p.from),
              child: Row(children: [
                pAv(p.from, r: 18),
                const SizedBox(width: 8),
                Flexible(child: fw.Text(pName(p.from), style: white, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (p.from != me!.u) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white70),
                        visualDensity: VisualDensity.compact),
                    onPressed: () => toggleFollow(p.from),
                    child: fw.Text(T(isFol ? 'إلغاء المتابعة' : 'متابعة')),
                  ),
                ],
              ]),
            ),
            if (cap.isNotEmpty) ...[
              const SizedBox(height: 8),
              fw.Text(cap, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
            ],
            if (p.from == me!.u)
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white, visualDensity: VisualDensity.compact),
                onPressed: () => editCover(p),
                icon: const Icon(Icons.photo_size_select_actual_outlined, size: 18),
                label: const Text('تعديل الغلاف'),
              ),
          ]),
        ),
        PositionedDirectional(
          end: 8,
          bottom: 24,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              icon: SparkIcon(liked: liked, size: 32, off: Colors.white),
              onPressed: () => toggleLike(p),
            ),
            fw.Text('${p.likes.length}', style: white),
            const SizedBox(height: 8),
            IconButton(
                icon: const Icon(Icons.mode_comment_outlined, color: Colors.white, size: 28),
                onPressed: () => showComments(p)),
            fw.Text('${ccount[p.id] ?? 0}', style: white),
            const SizedBox(height: 8),
            IconButton(icon: const Icon(Icons.share_rounded, color: Colors.white, size: 30), onPressed: () => sharePost(p)),
            if (p.from == me!.u)
              IconButton(icon: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 30), onPressed: () => delPost(p, false))
            else
              userMenu(p.from, postId: p.id, color: Colors.white),
            if (p.from == me!.u) ...[
              const SizedBox(height: 4),
              const OrxEye(size: 24, color: Colors.white),
              fw.Text('${vcount[p.id] ?? 0}', style: white),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget reelsView() {
    if (reelsList.isEmpty) {
      return empty(Icons.smart_display_outlined, 'مفيش ريلز لسه', 'انشر أول ريل',
          action: FilledButton.icon(
              onPressed: uploading ? null : newReel,
              icon: const Icon(Icons.video_call_outlined),
              label: const Text('ريل جديد')));
    }
    if (reelIdx >= reelsList.length) reelIdx = 0;
    final cr = reelsList[reelIdx];
    if (cr.srv) markViewed('post', cr.id, cr.from);
    return Stack(children: [
      PageView.builder(
        controller: reelCtl,
        scrollDirection: Axis.vertical,
        itemCount: reelsList.length,
        onPageChanged: (i) => setState(() => reelIdx = i),
        itemBuilder: (c, i) => reelPage(reelsList[i], i == reelIdx),
      ),
      PositionedDirectional(
        top: 8,
        end: 12,
        child: FilledButton.tonalIcon(
          onPressed: uploading ? null : newReel,
          icon: const Icon(Icons.video_call_outlined),
          label: const Text('ريل جديد'),
        ),
      ),
      if (uploading) const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator()),
    ]);
  }

  // ---------- safety: block, report, delete account, comments ----------
  String msgTime(String id) {
    if (id.length < 16) return '';
    final us = int.tryParse(id.substring(id.length - 16));
    if (us == null) return '';
    final d = DateTime.fromMicrosecondsSinceEpoch(us);
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  void blockUser(String u) {
    dropFollows(u);
    setState(() {
      blocked.add(u);
      following.remove(u);
      followers.remove(u);
      stories.removeWhere((s) => s.from == u);
      if (cur == 'p:$u') cur = null;
      if (view == 'chat' && cur == null) view = 'home';
      if (view == 'profile' && profU == u) view = 'feed';
    });
    save();
    syncBlock(u, true);
    snack('تم الحظر');
  }

  void unblockUser(String u) {
    setState(() => blocked.remove(u));
    save();
    syncBlock(u, false);
    snack('تم إلغاء الحظر');
  }

  Future<void> syncBlock(String u, bool on) async {
    if (!netReady || me == null) return;
    try {
      if (!await cloud.ensure()) return;
      if (on) {
        await cloud.rest('POST', '/rest/v1/blocks?on_conflict=blocker,blocked',
            headers: {'Prefer': 'resolution=ignore-duplicates,return=minimal'}, body: {'blocker': me!.u, 'blocked': u});
      } else {
        await cloud.rest('DELETE', '/rest/v1/blocks?blocker=eq.${enc(me!.u)}&blocked=eq.${enc(u)}');
      }
    } catch (_) {}
  }

  Future<void> syncAllBlocks() async {
    if (blocked.isEmpty || me == null) return;
    try {
      if (!await cloud.ensure()) return;
      await cloud.rest('POST', '/rest/v1/blocks?on_conflict=blocker,blocked',
          headers: {'Prefer': 'resolution=ignore-duplicates,return=minimal'},
          body: [for (final u in blocked) {'blocker': me!.u, 'blocked': u}]);
    } catch (_) {}
  }

  Widget userMenu(String u, {String? postId, Color? color}) {
    if (u == me!.u) return const SizedBox.shrink();
    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert_rounded, color: color),
      onSelected: (v) {
        if (v == 'r') {
          reportDialog(u, postId: postId);
        } else if (v == 'b') {
          if (blocked.contains(u)) {
            unblockUser(u);
          } else {
            blockUser(u);
          }
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'r', child: Text(postId != null ? 'إبلاغ عن المحتوى' : 'إبلاغ عن المستخدم')),
        PopupMenuItem(value: 'b', child: Text(blocked.contains(u) ? 'إلغاء الحظر' : 'حظر المستخدم')),
      ],
    );
  }

  Future<void> reportDialog(String target, {String? postId}) async {
    const reasons = ['محتوى مزعج أو سبام', 'محتوى غير لائق', 'تحرش أو إساءة', 'انتحال شخصية', 'سبب آخر'];
    var sel = 0;
    final t = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, st) => AlertDialog(
          title: Text(postId != null ? 'إبلاغ عن المحتوى' : 'إبلاغ عن المستخدم'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < reasons.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(sel == i ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      color: Theme.of(c).colorScheme.primary),
                  title: Text(reasons[i]),
                  onTap: () => st(() => sel = i),
                ),
              TextField(
                controller: t,
                maxLength: 200,
                maxLines: 2,
                decoration: InputDecoration(hintText: T('تفاصيل إضافية (اختياري)')),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إرسال')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (!netReady || !await cloud.ensure()) return snack('الإبلاغ يحتاج إنترنت');
    final done = await srvInsert('reports', {
      'reporter': me!.u,
      'target': target,
      'post_id': postId,
      'reason': reasons[sel],
      'details': t.text.trim(),
    });
    snack(done ? 'تم إرسال البلاغ، شكراً لك' : 'تعذر إرسال البلاغ');
  }

  void showBlocked() => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (c) => StatefulBuilder(
          builder: (c, st) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('الحسابات المحظورة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
                Flexible(
                  child: blocked.isEmpty
                      ? const Padding(padding: EdgeInsets.all(32), child: Text('مفيش حسابات محظورة'))
                      : ListView(shrinkWrap: true, children: [
                          for (final u in blocked.toList())
                            ListTile(
                              leading: av(prof(u).a),
                              title: nm(u, prof(u).n),
                              subtitle: Text('\u200e@$u'),
                              trailing: TextButton(
                                onPressed: () {
                                  unblockUser(u);
                                  st(() {});
                                },
                                child: const Text('إلغاء الحظر'),
                              ),
                            ),
                        ]),
                ),
              ]),
            ),
          ),
        ),
      );

  Future<void> confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف الحساب'),
        content: const Text(
            'هيتم حذف حسابك وكل بياناتك نهائياً من السيرفر ومن الجهاز: الملف الشخصي والمنشورات والقصص والتعليقات والرسائل. مينفعش نرجّعها بعد كده.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (ok == true) await deleteAccount();
  }

  Future<void> purgeMedia() async {
    try {
      final id = cloud.uid;
      if (id == null) return;
      final names = <String>[];
      for (final f in ['a', 'p', 's', 'r', 'm']) {
        final r = await cloud.rest('POST', '/storage/v1/object/list/orx',
            body: {'prefix': f, 'limit': 1000, 'search': id});
        if (r.$1 == 200 && r.$2 is List) {
          for (final o in (r.$2 as List)) {
            final n = (o as Map)['name'];
            if (n is String && n.contains(id)) names.add('$f/$n');
          }
        }
      }
      if (names.isNotEmpty) await cloud.rest('DELETE', '/storage/v1/object/orx', body: {'prefixes': names});
    } catch (_) {}
  }

  Future<void> deleteAccount() async {
    if (!await cloud.ensure()) return snack('لازم تكون متصل بالإنترنت عشان تحذف الحساب');
    await purgeMedia();
    final r = await cloud.rest('POST', '/rest/v1/rpc/delete_my_account', body: {});
    if (r.$1 < 200 || r.$1 >= 300) return snack('تعذر حذف الحساب من السيرفر، جرّب تاني');
    await wipeLocal();
  }

  Future<void> confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text(
            'هتتمسح المحادثات والبيانات اللي على الجهاز ده. لما تدخل تاني بحسابك هترجع منشوراتك وبياناتك من السيرفر، لكن مش المحادثات القديمة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج')),
        ],
      ),
    );
    if (ok == true) {
      await unregisterPush();
      await wipeLocal();
    }
  }

  Future<void> confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('إعادة ضبط التطبيق'),
        content: const Text(
            'هيتمسح كل اللي على الجهاز ده (المحادثات والمفاتيح والإعدادات) وترجع تسجّل من الأول باسم مستخدم جديد. حسابك القديم على السيرفر مش هيتحذف (لو عايز تحذفه استخدم حذف الحساب).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إعادة ضبط')),
        ],
      ),
    );
    if (ok == true) await wipeLocal();
  }

  Future<void> wipeLocal() async {
    poll?.cancel();
    socialTimer?.cancel();
    statsTimer?.cancel();
    backupTimer?.cancel();
    backedUp.clear();
    readIn.clear();
    restoredOnce = false;
    try {
      Nearby().stopAllEndpoints();
      Nearby().stopAdvertising();
      Nearby().stopDiscovery();
    } catch (_) {}
    try {
      final d = await getApplicationDocumentsDirectory();
      for (final f in d.listSync()) {
        try {
          f.deleteSync(recursive: true);
        } catch (_) {}
      }
    } catch (_) {}
    cloud.at = null;
    cloud.rt = null;
    cloud.uid = null;
    lastMsgId = 0;
    cavSrc = null;
    cav = null;
    xkp = null;
    uCtl.clear();
    nCtl.clear();
    bCtl.clear();
    kCtl.clear();
    nameState = '';
    pCtl.clear();
    p2Ctl.clear();
    isPrivate = false;
    showStatus = true;
    pendingOut.clear();
    reqIn.clear();
    pinfo.clear();
    authMode = 'login';
    cloud.dead = false;
    viewed.clear();
    myStoryLikes.clear();
    if (!mounted) return;
    setState(() {
      contacts.clear();
      msgs.clear();
      groups.clear();
      stories.clear();
      certs.clear();
      posts.clear();
      following.clear();
      followers.clear();
      myLikes.clear();
      blocked.clear();
      stats.clear();
      explore.clear();
      reelsList.clear();
      userPosts.clear();
      cprof.clear();
      avSeen.clear();
      outbox.clear();
      ccount.clear();
      who.clear();
      peers.clear();
      tmpAv = null;
      cur = null;
      view = 'feed';
      editing = false;
      on = false;
      netReady = false;
      netMsg = '';
      me = null;
    });
  }

  Future<void> showComments(Post p) async {
    if (!p.srv) return snack('التعليقات بتحتاج إنترنت');
    if (!netReady) return snack(netMsg.isEmpty ? 'الإنترنت لسه بيتجهز، جرّب بعد ثواني' : netMsg);
    final t = TextEditingController();
    var list = <Map>[];
    final cl = <String, Set<String>>{};
    var loading = true;
    var started = false;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, st) {
          Future<void> load() async {
            final r = await cloud.rest('GET',
                '/rest/v1/comments?post_id=eq.${Uri.encodeComponent(p.id)}&order=created_at.asc&limit=200');
            if (r.$1 == 200 && r.$2 is List) {
              list = [for (final e in (r.$2 as List)) Map.from(e as Map)];
              ccount[p.id] = list.length;
              loadInfo({for (final e in list) e['author'] as String});
              cl.clear();
              if (list.isNotEmpty) {
                final ids = [for (final e in list) Uri.encodeComponent(e['id'] as String)].join(',');
                final rl = await cloud.rest('GET', '/rest/v1/comment_likes?comment_id=in.($ids)&select=comment_id,u&limit=5000');
                if (rl.$1 == 200 && rl.$2 is List) {
                  for (final x in (rl.$2 as List)) {
                    cl.putIfAbsent((x as Map)['comment_id'] as String, () => <String>{}).add(x['u'] as String);
                  }
                }
              }
            }
            if (mounted) {
              st(() => loading = false);
              setState(() {});
            }
          }

          Future<void> send() async {
            final body = t.text.trim();
            if (body.isEmpty) return;
            t.clear();
            final id = '${me!.u}${DateTime.now().microsecondsSinceEpoch}';
            final ok = await srvInsert('comments', {'id': id, 'post_id': p.id, 'author': me!.u, 'body': body});
            if (!ok) snack('تعذر إرسال التعليق');
            await load();
          }

          Future<void> spark(String id) async {
            if (!await cloud.ensure()) return snack('تعذر تسجيل التفاعل');
            final set = cl.putIfAbsent(id, () => <String>{});
            final had = set.contains(me!.u);
            st(() => had ? set.remove(me!.u) : set.add(me!.u));
            HapticFeedback.selectionClick();
            final r = had
                ? await cloud.rest('DELETE',
                    '/rest/v1/comment_likes?comment_id=eq.${Uri.encodeComponent(id)}&u=eq.${Uri.encodeComponent(me!.u)}')
                : await cloud.rest('POST', '/rest/v1/comment_likes',
                    headers: {'Prefer': 'return=minimal,resolution=ignore-duplicates'},
                    body: {'comment_id': id, 'u': me!.u});
            if (r.$1 < 200 || r.$1 >= 300) {
              st(() => had ? set.add(me!.u) : set.remove(me!.u));
              snack('تعذر تسجيل التفاعل');
            }
          }

          Widget sparkBtn(Map e) {
            final id = e['id'] as String;
            final set = cl[id] ?? const <String>{};
            final on = set.contains(me!.u);
            return InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => spark(id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SparkIcon(liked: on, size: 20),
                  if (set.isNotEmpty)
                    fw.Text('${set.length}',
                        style: TextStyle(
                            fontSize: 11,
                            color: on ? const Color(0xFFFFC400) : Theme.of(c).colorScheme.onSurfaceVariant)),
                ]),
              ),
            );
          }

          if (!started) {
            started = true;
            load();
          }
          final shown = list.where((e) => !blocked.contains(e['author'])).toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 12),
            child: SizedBox(
              height: MediaQuery.of(c).size.height * 0.6,
              child: Column(children: [
                const Text('التعليقات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Expanded(
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : (shown.isEmpty
                          ? empty(Icons.mode_comment_outlined, 'مفيش تعليقات لسه', 'كن أول من يعلّق')
                          : ListView(children: [
                              for (final e in shown)
                                ListTile(
                                  leading: pAv(e['author'] as String, r: 16),
                                  title: nm(e['author'] as String, pName(e['author'] as String),
                                      st: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                  subtitle: fw.Text((e['body'] ?? '') as String),
                                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                    sparkBtn(e),
                                    e['author'] == me!.u
                                      ? IconButton(
                                          icon: const Icon(Icons.delete_outline_rounded),
                                          onPressed: () async {
                                            await cloud.rest('DELETE',
                                                '/rest/v1/comments?id=eq.${Uri.encodeComponent(e['id'] as String)}');
                                            await load();
                                          },
                                        )
                                      : userMenu(e['author'] as String, postId: p.id),
                                  ]),
                                ),
                            ])),
                ),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: t,
                      minLines: 1,
                      maxLines: 3,
                      maxLength: 300,
                      decoration: fld(c, hint: 'اكتب تعليق...').copyWith(counterText: ''),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(icon: const Icon(Icons.send_rounded), onPressed: send),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }

  // ---------- views, story likes, username check ----------
  void markViewed(String kind, String? id, String owner) {
    if (id == null || me == null || owner == me!.u || !netReady) return;
    final key = '$kind:$id';
    if (viewed.contains(key)) return;
    viewed.add(key);
    if (viewed.length > 800) viewed.remove(viewed.first);
    viewQueue.add({'kind': kind, 'item_id': id, 'viewer': me!.u});
    viewTimer ??= Timer(const Duration(seconds: 2), flushViews);
  }

  Future<void> flushViews() async {
    viewTimer = null;
    if (viewQueue.isEmpty) return;
    final batch = List<Map>.of(viewQueue);
    viewQueue.clear();
    void undo() {
      for (final b in batch) {
        viewed.remove('${b['kind']}:${b['item_id']}');
      }
    }

    if (!await cloud.ensure()) return undo();
    final r = await cloud.rest('POST', '/rest/v1/views',
        headers: {'Prefer': 'return=minimal,resolution=ignore-duplicates'}, body: batch);
    if (r.$1 < 200 || r.$1 >= 300) undo();
    save();
  }

  Future<void> toggleStoryLike(Story s) async {
    final id = s.sid;
    if (id == null) return;
    final v = !myStoryLikes.contains(id);
    setState(() {
      if (v) {
        myStoryLikes.add(id);
      } else {
        myStoryLikes.remove(id);
      }
    });
    save();
    if (!await cloud.ensure()) return;
    final r = v
        ? await cloud.rest('POST', '/rest/v1/story_likes',
            headers: {'Prefer': 'return=minimal,resolution=ignore-duplicates'},
            body: {'story_id': id, 'u': me!.u})
        : await cloud.rest('DELETE', '/rest/v1/story_likes?story_id=eq.${Uri.encodeComponent(id)}&u=eq.${me!.u}');
    if (r.$1 < 200 || r.$1 >= 300) snack('تعذر تسجيل الإعجاب');
  }

  Future<void> refreshStats() async {
    if (!netReady || me == null || !await cloud.ensure()) return;
    await pullOwnerStats();
    loadPro();
    if (me != null) loadAuto([me!.u]);
    if (mounted) setState(() {});
  }

  Future<void> pullOwnerStats() async {
    final pids = <String>{
      for (final p in posts)
        if (p.srv && p.from == me!.u) p.id,
      for (final p in reelsList)
        if (p.from == me!.u) p.id,
      for (final p in (userPosts[me!.u] ?? <Post>[])) p.id,
    }.toList();
    if (pids.isNotEmpty) {
      final r = await cloud.rest('GET', '/rest/v1/views?kind=eq.post&item_id=in.(${pids.join(',')})&select=item_id&limit=10000');
      if (r.$1 == 200 && r.$2 is List) {
        vcount.clear();
        for (final e in (r.$2 as List)) {
          final k = e['item_id'] as String;
          vcount[k] = (vcount[k] ?? 0) + 1;
        }
      }
    }
    final sids = [
      for (final s in stories)
        if (s.from == me!.u && s.sid != null && s.live) s.sid!,
    ];
    if (sids.isNotEmpty) {
      final j = sids.join(',');
      final r1 = await cloud.rest('GET', '/rest/v1/views?kind=eq.story&item_id=in.($j)&select=item_id&limit=10000');
      if (r1.$1 == 200 && r1.$2 is List) {
        sviews.clear();
        for (final e in (r1.$2 as List)) {
          final k = e['item_id'] as String;
          sviews[k] = (sviews[k] ?? 0) + 1;
        }
      }
      final r2 = await cloud.rest('GET', '/rest/v1/story_likes?story_id=in.($j)&select=story_id&limit=10000');
      if (r2.$1 == 200 && r2.$2 is List) {
        slikes.clear();
        for (final e in (r2.$2 as List)) {
          final k = e['story_id'] as String;
          slikes[k] = (slikes[k] ?? 0) + 1;
        }
      }
    }
  }

  Future<bool> nameTaken(String u) async {
    try {
      final r = await cloud.rest('POST', '/rest/v1/rpc/username_available', body: {'p_u': u}, auth: false);
      if (r.$1 == 200 && r.$2 is bool) return !(r.$2 as bool);
    } catch (_) {}
    return false;
  }

  void onNameChanged(String v) {
    nameTimer?.cancel();
    final u = v.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u)) {
      setState(() => nameState = '');
      return;
    }
    setState(() => nameState = 'checking');
    nameTimer = Timer(const Duration(milliseconds: 600), () async {
      final t = await nameTaken(u);
      if (!mounted || uCtl.text.trim().toLowerCase() != u) return;
      setState(() => nameState = t ? 'taken' : 'ok');
    });
  }

  // ---------- voice ----------
  String fmt(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  Future<void> startRec() async {
    final st = await Permission.microphone.request();
    if (!st.isGranted) return snack('اسمح للتطبيق باستخدام المايك');
    try {
      final d = await getApplicationDocumentsDirectory();
      recPath = '${d.path}/v_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await rec.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 22050),
          path: recPath!);
      setState(() {
        recording = true;
        recSecs = 0;
      });
      recTimer?.cancel();
      recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => recSecs++);
        if (recSecs >= 120) stopRec(send: true);
      });
    } catch (_) {
      snack('تعذر بدء التسجيل');
    }
  }

  Future<void> stopRec({required bool send}) async {
    recTimer?.cancel();
    String? p;
    try {
      p = await rec.stop();
    } catch (_) {}
    final secs = recSecs;
    if (mounted) setState(() => recording = false);
    if (p == null) return;
    if (send && secs >= 1 && cur != null) {
      post(cur!, aud: p);
    } else {
      try {
        await File(p).delete();
      } catch (_) {}
    }
  }

  Future<void> togglePlay(Msg m) async {
    if (m.aud == null) return;
    await player.stop();
    if (playing == m.i) {
      setState(() => playing = null);
      return;
    }
    setState(() => playing = m.i);
    try {
      await player.play(DeviceFileSource(m.aud!));
    } catch (_) {
      if (mounted) setState(() => playing = null);
    }
  }

  // ---------- reactions ----------
  void react(Msg m, String e) {
    final had = m.r[me!.u];
    setState(() {
      if (had == e) {
        m.r.remove(me!.u);
      } else {
        m.r[me!.u] = e;
      }
    });
    save();
    final pay = {'k': 'rx', 'i': m.i, 'e': m.r[me!.u]};
    for (final id in targets(m.c)) {
      sendJ(id, pay);
    }
  }

  void gotReact(String id, String u, Map j) {
    final m = msgs.where((x) => x.i == j['i']).firstOrNull;
    if (m == null) return;
    var by = u;
    if (m.c.startsWith('g:')) {
      final g = groups[m.c.substring(2)];
      if (g == null) return;
      final ok = {...g.m, g.o};
      if (u == g.o && j['o'] is String) by = j['o'] as String;
      if (!ok.contains(by) || !ok.contains(u)) return;
      if (g.o == me!.u) {
        for (final t2 in targets(m.c, skip: id)) {
          sendJ(t2, {...j, 'o': by});
        }
      }
    } else if (m.c != 'p:$u') {
      return;
    }
    final e = j['e'] as String?;
    setState(() {
      if (e == null) {
        m.r.remove(by);
      } else {
        m.r[by] = e;
      }
    });
    save();
  }

  void msgMenu(Msg m) => showModalBottomSheet(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final e in reacts)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      Navigator.pop(c);
                      react(m, e);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: m.r[me!.u] == e
                          ? BoxDecoration(shape: BoxShape.circle, color: Theme.of(c).colorScheme.primaryContainer)
                          : null,
                      child: Text(e, style: const TextStyle(fontSize: 28)),
                    ),
                  ),
              ]),
            ),
            if (m.t != null)
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('نسخ'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: m.t!));
                  Navigator.pop(c);
                },
              ),
          ]),
        ),
      );

  // ---------- social: follow / posts / likes / share ----------
  Map postMeta(Post p) => {
        'k': 'po',
        'i': p.id,
        'f': p.from,
        't': p.text,
        'a': p.at.millisecondsSinceEpoch,
        'l': p.likes.toList(),
        'im': p.im,
        'ip': p.ip,
      };

  void syncSocial(String id, String u) {
    sendJ(id, {'k': 'fs', 'f': following.contains(u)});
    final mine = posts.where((p) => p.from == me!.u).toList()..sort((a, b) => b.at.compareTo(a.at));
    for (final p in mine.take(30)) {
      sendJ(id, postMeta(p));
    }
  }

  Future<void> gotPost(String id, String u, Map j) async {
    final pid = j['i'] as String;
    final lk = Set<String>.from((j['l'] as List?) ?? []);
    final mineLike = myLikes.contains(pid);
    final had = lk.contains(me!.u);
    if (mineLike) {
      lk.add(me!.u);
    } else {
      lk.remove(me!.u);
    }
    if (mineLike && !had) sendJ(id, {'k': 'pl', 'i': pid, 'v': true});
    if (!mineLike && had) sendJ(id, {'k': 'pl', 'i': pid, 'v': false});
    Post post;
    final ex = posts.where((x) => x.id == pid).firstOrNull;
    if (ex == null) {
      post = Post(pid, u,
          text: j['t'] as String?,
          im: j['im'] == true,
          at: DateTime.fromMillisecondsSinceEpoch(j['a'] as int),
          likes: lk);
      posts.add(post);
    } else {
      post = ex;
      post.likes = lk;
    }
    setState(() {});
    save();
    if (post.im && (post.img == null || !File(post.img!).existsSync())) {
      final ipath = j['ip'] as String?;
      if (ipath != null) {
        final b = await cloud.download(ipath);
        if (b != null) {
          final d = await getApplicationDocumentsDirectory();
          final pth = '${d.path}/pi_${DateTime.now().microsecondsSinceEpoch}.jpg';
          await File(pth).writeAsBytes(b);
          post.ip = ipath;
          if (mounted) setState(() => post.img = pth);
          save();
        }
      } else {
        sendJ(id, {'k': 'pr', 'i': pid});
      }
    }
  }

  String enc(String x) => Uri.encodeComponent(x);

  /// المتابعة على السيرفر (حساب عام = مباشرة، حساب خاص = طلب)
  Future<void> toggleFollow(String u) async {
    if (!netReady || !await cloud.ensure()) return snack('المتابعة بتحتاج إنترنت');
    final had = following.contains(u) || pendingOut.contains(u);
    if (had) {
      setState(() {
        following.remove(u);
        pendingOut.remove(u);
      });
      final r = await cloud.rest('DELETE', '/rest/v1/follows?follower=eq.${enc(me!.u)}&followee=eq.${enc(u)}',
          headers: {'x-orx-unfollow': '1'});
      if (r.$1 < 200 || r.$1 >= 300) snack('تعذر إلغاء المتابعة');
    } else {
      final r = await cloud.rest('POST', '/rest/v1/follows',
          headers: {'Prefer': 'return=representation,resolution=ignore-duplicates'},
          body: {'follower': me!.u, 'followee': u});
      if (r.$1 < 200 || r.$1 >= 300) {
        snack('تعذرت المتابعة');
      } else {
        var st = 'accepted';
        if (r.$2 is List && (r.$2 as List).isNotEmpty) st = ((r.$2 as List).first as Map)['status'] as String;
        setState(() {
          if (st == 'pending') {
            pendingOut.add(u);
          } else {
            following.add(u);
          }
        });
        if (st == 'accepted') pullSocial();
      }
    }
    save();
    await syncFollows();
  }

  Future<void> loadNotifs() async {
    if (me == null || !netReady || !await cloud.ensure()) return;
    final r = await cloud.rest('GET', '/rest/v1/user_notifs?select=id,kind,from_u,is_read,created_at&order=created_at.desc&limit=50');
    if (r.$1 != 200 || r.$2 is! List || !mounted) return;
    final l = [for (final e in r.$2 as List) Map<String, dynamic>.from(e as Map)].where((x) => !blocked.contains(x['from_u'])).toList();
    setState(() {
      notifs
        ..clear()
        ..addAll(l);
      notifUnread = l.where((x) => x['is_read'] != true).length;
    });
  }

  Future<void> markNotifsRead() async {
    if (notifUnread == 0) return;
    await cloud.rest('PATCH', '/rest/v1/user_notifs?is_read=eq.false', headers: {'Prefer': 'return=minimal'}, body: {'is_read': true});
    if (!mounted) return;
    setState(() {
      notifUnread = 0;
      for (final x in notifs) {
        x['is_read'] = true;
      }
    });
  }

  Future<void> syncFollows() async {
    if (me == null || !netReady || !await cloud.ensure()) return;
    final m = enc(me!.u);
    final r = await cloud.rest('GET', '/rest/v1/follows?or=(follower.eq.$m,followee.eq.$m)&select=follower,followee,status&limit=5000');
    if (r.$1 != 200 || r.$2 is! List) return;
    final fg = <String>{}, fr = <String>{}, po = <String>{}, ri = <String>{};
    for (final x in r.$2 as List) {
      final a = (x as Map)['follower'] as String, b = x['followee'] as String, ok = x['status'] == 'accepted';
      if (blocked.contains(a) || blocked.contains(b)) continue;
      if (a == me!.u) {
        (ok ? fg : po).add(b);
      } else {
        (ok ? fr : ri).add(a);
      }
    }
    if (!mounted) return;
    setState(() {
      following
        ..clear()
        ..addAll(fg);
      followers
        ..clear()
        ..addAll(fr);
      pendingOut
        ..clear()
        ..addAll(po);
      reqIn
        ..clear()
        ..addAll(ri);
    });
    save();
    if (view == 'people') loadInfo({...fg, ...fr, ...po, ...ri});
    loadNotifs();
  }

  Future<void> dropFollows(String u) async {
    if (!netReady || !await cloud.ensure()) return;
    final m = enc(me!.u), f = enc(u);
    await cloud.rest('DELETE', '/rest/v1/follows?follower=eq.$m&followee=eq.$f');
    await cloud.rest('DELETE', '/rest/v1/follows?follower=eq.$f&followee=eq.$m');
  }

  Future<void> loadInfo(Iterable<String> us) async {
    final need = us.where((u) => u != me?.u).toSet();
    if (need.isEmpty || !netReady || !await cloud.ensure()) return;
    loadAuto(need);
    loadCats(need);
    final r = await cloud.rest('GET',
        '/rest/v1/profiles?u=in.(${need.map(enc).join(',')})&select=u,n,av,last_seen,show_status,is_private&limit=500');
    if (r.$1 != 200 || r.$2 is! List || !mounted) return;
    setState(() {
      for (final x in r.$2 as List) {
        pinfo[(x as Map)['u'] as String] = Map.from(x);
      }
    });
  }

  // ---------- الإشعارات (FCM) ----------
  final List<String> pushLog = [];
  bool pushReported = false;

  Future<void> pushReport() async {
    if (pushReported || !mounted) return;
    pushReported = true;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حالة الإشعارات'),
        content: SingleChildScrollView(child: SelectableText(pushLog.join('\n'))),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('تمام'))],
      ),
    );
  }

  Future<void> initPush() async {
    if (me == null || !netReady || pushDone) return;
    pushLog
      ..clear()
      ..add('Firebase شغال: $fcmOn ${fcmErr.isEmpty ? "" : fcmErr}');
    if (!fcmOn) {
      await pushReport();
      return;
    }
    try {
      final fm = FirebaseMessaging.instance;
      final perm = await fm.requestPermission();
      pushLog.add('الإذن: ${perm.authorizationStatus.name}');
      if (perm.authorizationStatus == AuthorizationStatus.denied) {
        await pushReport();
        return;
      }
      final tok = await fm.getToken();
      pushLog.add('التوكن: ${tok == null ? "لا يوجد" : "${tok.substring(0, 12)}..."}');
      if (tok == null) {
        await pushReport();
        return;
      }
      pushDone = true;
      final code = await savePushToken(tok);
      pushLog.add('حفظ التوكن في السيرفر: $code');
      if (code < 200 || code >= 300) {
        pushDone = false;
      } else {
        pushReported = true; // نجح كل شيء: لا نعرض نافذة التشخيص
      }
      pushSubs
        ..add(fm.onTokenRefresh.listen(savePushToken))
        ..add(FirebaseMessaging.onMessage.listen(onPushForeground))
        ..add(FirebaseMessaging.onMessageOpenedApp.listen(onPushOpen));
      final first = await fm.getInitialMessage();
      if (first != null) onPushOpen(first);
    } catch (e) {
      pushDone = false;
      pushLog.add('خطأ: $e');
    }
    await pushReport();
  }

  Future<int> savePushToken(String t) async {
    pushToken = t;
    if (!await cloud.ensure()) return -2;
    final r = await cloud.rest('POST', '/rest/v1/rpc/register_push_token', body: {'p_token': t});
    return r.$1;
  }

  Future<void> unregisterPush() async {
    for (final sub in pushSubs) {
      sub.cancel();
    }
    pushSubs.clear();
    pushDone = false;
    if (!fcmOn) return;
    try {
      if (pushToken != null && await cloud.ensure()) {
        await cloud.rest('POST', '/rest/v1/rpc/unregister_push_token', body: {'p_token': pushToken});
      }
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
    pushToken = null;
  }

  void onPushForeground(RemoteMessage m) {
    final d = m.data;
    if (d['t'] == 'msg' && cur == 'p:${d['u'] ?? d['from']}') return;
    if (d['t'] == 'req' || d['t'] == 'follow') syncFollows();
    final txt = [m.notification?.title, m.notification?.body].whereType<String>().join(': ');
    if (txt.isNotEmpty && mounted) snack(txt);
  }

  void onPushOpen(RemoteMessage m) {
    final d = m.data;
    final t = d['t'];
    final fu = d['u'] ?? d['from'];
    if (t == 'msg' && fu != null) {
      messageUser(fu.toString());
    } else if (t == 'req') {
      openPeople('requests');
    } else if (t == 'follow') {
      openPeople('friends');
    } else if (mounted) {
      setState(() => view = 'feed');
    }
  }

  Future<void> loadAuto(Iterable<String> us) async {
    final l = us.toSet().toList();
    if (l.isEmpty || !netReady || !await cloud.ensure()) return;
    final r = await cloud.rest('POST', '/rest/v1/rpc/auto_verified_among', body: {'p_us': l});
    if (r.$1 == 200 && r.$2 is List && mounted) {
      final yes = {for (final x in r.$2 as List) x.toString()};
      setState(() {
        for (final u in l) {
          autoV[u] = yes.contains(u);
        }
      });
    }
    await loadPlus(l);
  }

  Future<void> loadPlus(List<String> l) async {
    final r = await cloud.rest('POST', '/rest/v1/rpc/plus_among', body: {'p_us': l});
    if (r.$1 != 200 || r.$2 is! List || !mounted) return;
    final yes = {for (final x in r.$2 as List) x.toString()};
    setState(() {
      for (final u in l) {
        plusU[u] = yes.contains(u);
      }
    });
    if (me != null && l.contains(me!.u)) {
      if (yes.contains(me!.u)) {
        final d = await cloud.rest('POST', '/rest/v1/rpc/my_plus_until', body: {});
        if (d.$1 == 200 && d.$2 is String && mounted) {
          setState(() => plusUntil = DateTime.tryParse(d.$2 as String)?.toLocal());
        }
      } else {
        plusUntil = null;
        if (accentIdx.value >= kPlusFrom) {
          accentIdx.value = 0;
          save();
        }
      }
    }
  }

  Future<void> loadCounts(String u) async {
    final r = await cloud.rest('POST', '/rest/v1/rpc/follow_counts', body: {'p_u': u});
    if (r.$1 == 200 && r.$2 is Map && mounted) {
      final m = r.$2 as Map;
      setState(() => stats[u] = [(m['fr'] ?? 0) as int, (m['fg'] ?? 0) as int]);
    }
  }

  Future<void> heartbeat() async {
    if (!showStatus || me == null) return;
    await cloud.rest('PATCH', '/rest/v1/profiles?u=eq.${enc(me!.u)}',
        headers: {'Prefer': 'return=minimal'}, body: {'last_seen': DateTime.now().toUtc().toIso8601String()});
  }

  Future<void> setProfileFlag(Map<String, dynamic> f) async {
    if (!netReady || !await cloud.ensure()) return snack('لازم تكون متصل بالإنترنت');
    final r = await cloud.rest('PATCH', '/rest/v1/profiles?u=eq.${enc(me!.u)}',
        headers: {'Prefer': 'return=minimal'}, body: f);
    if (r.$1 < 200 || r.$1 >= 300) {
      snack('تعذر حفظ الإعداد');
    } else if (f.containsKey('is_private')) {
      syncFollows();
    }
  }

  Future<void> answerReq(String u, bool ok) async {
    if (!netReady || !await cloud.ensure()) return snack('لازم تكون متصل بالإنترنت');
    final m = enc(me!.u), f = enc(u);
    final r = ok
        ? await cloud.rest('PATCH', '/rest/v1/follows?follower=eq.$f&followee=eq.$m',
            headers: {'Prefer': 'return=minimal'}, body: {'status': 'accepted'})
        : await cloud.rest('DELETE', '/rest/v1/follows?follower=eq.$f&followee=eq.$m');
    if (r.$1 < 200 || r.$1 >= 300) return snack('تعذر تنفيذ العملية');
    setState(() {
      reqIn.remove(u);
      if (ok) followers.add(u);
    });
    save();
    syncFollows();
  }

  Future<void> messageUser(String u) async {
    if (contacts[u]?.k == null) {
      if (!netReady) return snack('لازم تكون متصل بالإنترنت');
      if (await cloudProfile(u) == null) return snack('تعذر فتح المحادثة');
    }
    setState(() {
      cur = 'p:$u';
      view = 'chat';
    });
  }

  void openPeople(String tab) {
    setState(() {
      peopleTab = tab;
      pSearch.clear();
      view = 'people';
    });
    syncFollows();
    loadInfo({...following, ...followers, ...pendingOut, ...reqIn});
  }

  // ---------- الأشخاص: أصدقاء / أتابعهم / متابعوني / طلبات ----------
  String pName(String u) => u == me?.u ? me!.n : (contacts[u]?.n ?? (pinfo[u]?['n'] as String?) ?? u);

  Widget pAv(String u, {double r = 24}) {
    final Prof? c = u == me?.u ? me : contacts[u];
    final av = pinfo[u]?['av'] as String?;
    ImageProvider? img;
    if (c?.a != null && File(c!.a!).existsSync()) {
      img = FileImage(File(c.a!));
    } else if (av != null) {
      img = NetworkImage('$sbUrl/storage/v1/object/public/orx/$av');
    }
    return CircleAvatar(radius: r, backgroundImage: img, child: img == null ? const Icon(Icons.person_rounded) : null);
  }

  String statusText(String u) {
    if (!showStatus) return '';
    final p = pinfo[u];
    if (p == null || p['show_status'] == false) return '';
    final ls = DateTime.tryParse((p['last_seen'] ?? '').toString())?.toLocal();
    if (ls == null) return '';
    final m = DateTime.now().difference(ls).inMinutes;
    if (m < 2) return 'متصل الآن';
    if (m < 60) return isEn ? 'Last seen ${m}m ago' : 'آخر ظهور منذ $m د';
    if (m < 1440) return isEn ? 'Last seen ${m ~/ 60}h ago' : 'آخر ظهور منذ ${m ~/ 60} س';
    return isEn ? 'Last seen ${m ~/ 1440}d ago' : 'آخر ظهور منذ ${m ~/ 1440} يوم';
  }

  Widget personRow(String u, {Widget? trailing}) {
    final cs = Theme.of(context).colorScheme;
    final st = statusText(u);
    final on = st == 'متصل الآن';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openProf(u),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Stack(children: [
                pAv(u),
                if (on)
                  PositionedDirectional(
                    bottom: 0,
                    end: 0,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                          color: const Color(0xFF22C55E),
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.surfaceContainerLow, width: 2.5)),
                    ),
                  ),
              ]),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  nm(u, pName(u), st: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  fw.Text(st.isNotEmpty ? (on ? T(st) : st) : '\u200e@$u',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: on ? const Color(0xFF22C55E) : cs.onSurfaceVariant)),
                ]),
              ),
              if (trailing != null) trailing,
            ]),
          ),
        ),
      ),
    );
  }

  Widget requestCard(String u) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InkWell(
              onTap: () => openProf(u),
              child: Row(children: [
                pAv(u, r: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    nm(u, pName(u), st: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    fw.Text('\u200e@$u', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Text('عايز يتابعك', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text('اقبل طلبه عشان يشوف منشوراتك الخاصة.', style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    onPressed: () => answerReq(u, false),
                    child: const Text('رفض')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    onPressed: () => answerReq(u, true),
                    child: const Text('قبول')),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget peopleView() {
    final cs = Theme.of(context).colorScheme;
    final q = pSearch.text.trim().toLowerCase();
    final fr = following.where((u) => followers.contains(u)).toList();
    final tabs = <List<Object>>[
      ['friends', 'الأصدقاء', fr.length],
      ['following', 'أتابعهم', following.length],
      ['followers', 'متابعوني', followers.length],
      ['requests', 'الطلبات', reqIn.length],
    ];
    final base = peopleTab == 'friends'
        ? fr
        : (peopleTab == 'following' ? following.toList() : (peopleTab == 'followers' ? followers.toList() : reqIn.toList()));
    bool hit(String u) => q.isEmpty || u.contains(q) || pName(u).toLowerCase().contains(q);
    final list = base.where((u) => !blocked.contains(u) && hit(u)).toList()
      ..sort((a, b) => pName(a).toLowerCase().compareTo(pName(b).toLowerCase()));
    final pend = peopleTab == 'following' ? pendingOut.where(hit).toList() : <String>[];
    Widget msgBtn(String u) => FilledButton.tonal(
        style: FilledButton.styleFrom(
            minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 14)),
        onPressed: () => messageUser(u),
        child: const Text('رسالة'));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: TextField(
          controller: pSearch,
          onChanged: (_) => setState(() {}),
          decoration: fld(context, hint: 'ابحث عن شخص...', icon: Icons.search_rounded),
        ),
      ),
      Row(children: [
        for (final t in tabs)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => peopleTab = t[0] as String),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(t[1] as String,
                        style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: peopleTab == t[0] ? FontWeight.w800 : FontWeight.w500,
                            color: peopleTab == t[0] ? cs.primary : cs.onSurfaceVariant)),
                    if (t[0] == 'requests' && (t[2] as int) > 0)
                      Container(
                        margin: const EdgeInsetsDirectional.only(start: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(10)),
                        child: fw.Text('${t[2]}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cs.onPrimary)),
                      ),
                  ]),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 3,
                  width: peopleTab == t[0] ? 28 : 0,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: peopleTab == t[0] ? [BoxShadow(color: cs.primary.withOpacity(0.7), blurRadius: 8)] : null,
                  ),
                ),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 6),
      Expanded(
        child: (list.isEmpty && pend.isEmpty)
            ? (peopleTab == 'requests'
                ? empty(Icons.shield_outlined, 'مفيش طلبات', 'طلبات المتابعة على حسابك الخاص هتظهر هنا')
                : empty(Icons.people_outline_rounded, 'مفيش حد هنا لسه',
                    q.isEmpty ? 'ابحث عن ناس وتابعهم من المنشورات' : 'مفيش نتائج للبحث'))
            : ListView(padding: const EdgeInsets.only(bottom: 12), children: [
                for (final u in list)
                  peopleTab == 'requests' ? requestCard(u) : personRow(u, trailing: msgBtn(u)),
                if (pend.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                    child: Text('طلبات أرسلتها', style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
                  ),
                  for (final u in pend)
                    personRow(u,
                        trailing: OutlinedButton(
                            onPressed: () => toggleFollow(u), child: const Text('إلغاء الطلب'))),
                ],
              ]),
      ),
    ]);
  }

  void toggleLike(Post p) {
    final v = !myLikes.contains(p.id);
    setState(() {
      if (v) {
        myLikes.add(p.id);
        p.likes.add(me!.u);
      } else {
        myLikes.remove(p.id);
        p.likes.remove(me!.u);
      }
    });
    save();
    if (p.srv) {
      srvLike(p, v);
    } else if (p.from != me!.u) {
      sendUser(p.from, {'k': 'pl', 'i': p.id, 'v': v});
    }
  }

  Future<void> srvLike(Post p, bool v) async {
    if (!await cloud.ensure()) return;
    final r = v
        ? await cloud.rest('POST', '/rest/v1/likes',
            headers: {'Prefer': 'return=minimal,resolution=ignore-duplicates'},
            body: {'post_id': p.id, 'u': me!.u})
        : await cloud.rest('DELETE', '/rest/v1/likes?post_id=eq.${p.id}&u=eq.${me!.u}');
    if (r.$1 < 200 || r.$1 >= 300) snack('تعذر تسجيل الإعجاب');
  }

  Future<void> publishPost(String? text, String? img) async {
    final p = Post('${me!.u}${DateTime.now().microsecondsSinceEpoch}', me!.u,
        text: text, img: img, im: img != null);
    setState(() => posts.add(p));
    save();
    if (netReady && await cloud.ensure()) {
      String? media;
      var ok = true;
      if (img != null) {
        media = 'p/${cloud.uid}_${DateTime.now().microsecondsSinceEpoch}.jpg';
        ok = await cloud.upload(media, await File(img).readAsBytes(), 'image/jpeg');
      }
      if (ok && await srvInsert('posts', {'id': p.id, 'author': me!.u, 'kind': 'post', 'body': text, 'media': media})) {
        setState(() {
          p.srv = true;
          p.ip = media;
        });
        save();
        return;
      }
      snack('تعذر النشر على الإنترنت، اتحفظ عندك وهيوصل للقريبين منك');
    }
    for (final id in peers.where((id) => who.containsKey(id))) {
      sendJ(id, postMeta(p));
    }
  }

  void delPost(Post p, bool inSheet) {
    setState(() {
      posts.remove(p);
      explore.remove(p);
      reelsList.remove(p);
      for (final l in userPosts.values) {
        l.removeWhere((x) => x.id == p.id);
      }
    });
    save();
    if (p.srv && p.from == me!.u) cloud.rest('DELETE', '/rest/v1/posts?id=eq.${p.id}');
    if (inSheet) Navigator.pop(context);
  }

  Future<void> newPost() async {
    String? img;
    final t = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, st) {
          final cs = Theme.of(c).colorScheme;
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('منشور جديد', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () async {
                  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1080, imageQuality: 75);
                  if (f == null) return;
                  final k = await keep(f.path);
                  st(() => img = k);
                },
                child: Container(
                  height: 170,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(20)),
                  child: img == null
                      ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.add_photo_alternate_outlined, size: 36, color: cs.onSurfaceVariant),
                          const SizedBox(height: 6),
                          Text('أضف صورة (اختياري)', style: TextStyle(color: cs.onSurfaceVariant)),
                        ])
                      : Image.file(File(img!), fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 12),
              TextField(controller: t, maxLines: 4, maxLength: 500, decoration: fld(c, hint: 'اكتب تعليق...')),
              Row(children: [
                Expanded(child: TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء'))),
                const SizedBox(width: 8),
                Expanded(child: FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('نشر'))),
              ]),
            ]),
          );
        },
      ),
    );
    final im = img, txt = t.text.trim();
    if (ok == true && (im != null || txt.isNotEmpty)) {
      publishPost(txt.isEmpty ? null : txt, im);
      snack('تم النشر');
    }
  }

  void sendShare(String c, Post p) {
    final cap = (p.text ?? '').trim();
    post(c, t: '📤 منشور من @${p.from}${cap.isEmpty ? '' : '\n$cap'}');
    if (p.img != null && File(p.img!).existsSync()) post(c, img: p.img);
    if (targets(c).isNotEmpty) snack('تمت المشاركة');
  }

  void sharePost(Post p) {
    final items = <MapEntry<String, String>>[
      for (final g in groups.values) MapEntry('g:${g.o}', g.n),
      for (final x in contacts.values.where((x) => x.u != me!.u)) MapEntry('p:${x.u}', x.n),
    ];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('مشاركة في محادثة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            Flexible(
              child: items.isEmpty
                  ? const Padding(padding: EdgeInsets.all(32), child: Text('مفيش محادثات تشارك فيها لسه'))
                  : ListView(shrinkWrap: true, children: [
                      for (final e in items)
                        ListTile(
                          leading: Icon(e.key.startsWith('g:') ? Icons.group_rounded : Icons.person_rounded),
                          title: fw.Text(e.value),
                          trailing: const Icon(Icons.send_rounded),
                          onTap: () {
                            Navigator.pop(c);
                            sendShare(e.key, p);
                          },
                        ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }

  void showUsers(String title, Iterable<String> us) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              Flexible(
                child: us.isEmpty
                    ? const Padding(padding: EdgeInsets.all(32), child: Text('لا أحد هنا لسه'))
                    : ListView(shrinkWrap: true, children: [
                        for (final u in us)
                          ListTile(
                            leading: pAv(u, r: 22),
                            title: nm(u, pName(u)),
                            subtitle: Text('\u200e@$u'),
                            onTap: () {
                              Navigator.pop(c);
                              openProf(u);
                            },
                          ),
                      ]),
              ),
            ]),
          ),
        ),
      );

  Widget sideMenu() {
    final cs = Theme.of(context).colorScheme;
    Widget it(IconData i, String t, VoidCallback f, {Color? col}) => ListTile(
          leading: Icon(i, color: col),
          title: Text(t, style: TextStyle(color: col, fontWeight: FontWeight.w600)),
          onTap: () {
            Navigator.pop(context);
            f();
          },
        );
    return Drawer(
      backgroundColor: cs.surface,
      child: SafeArea(
        child: ListView(padding: EdgeInsets.zero, children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [cs.primary.withOpacity(0.18), Colors.transparent]),
            ),
            child: Row(children: [
              av(me!.a, r: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  fw.Text(me!.n,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  fw.Text('\u200e@${me!.u}', style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
          it(Icons.people_alt_outlined, 'الأصدقاء والمتابعون', () => openPeople('friends')),
          it(Icons.chat_bubble_outline_rounded, 'المحادثات', goHome),
          it(Icons.palette_outlined, 'المظهر', themeSheet),
          it(Icons.language_rounded, 'اللغة', langSheet),
          it(Icons.smart_toy_outlined, 'ORX AI', openAi),
          it(Icons.person_add_alt_1_rounded, 'دعوة صديق', inviteSheet),
          it(Icons.groups_2_outlined, 'المجتمعات', openCommunities),
          it(Icons.auto_awesome, 'ORX Plus', plusSheet),
          it(Icons.motion_photos_on_outlined, 'شكل الستوري', ringSheet),
          it(Icons.cloud_download_outlined, 'استرجاع المحادثات', restoreChatsUi),
          it(Icons.notifications_active_outlined, 'أصوات الإشعارات', soundSheet),
          it(Icons.lock_outline_rounded, 'خصوصية الحساب', privacySheet),
          it(Icons.wifi_rounded, 'الدردشة عبر الإنترنت', chatSheet),
          it(Icons.block_rounded, 'الحسابات المحظورة', showBlocked),
          it(Icons.flag_outlined, 'تقديم بلاغ', () => supportSheet(report: true)),
          it(Icons.help_outline_rounded, 'المساعدة والدعم', () => supportSheet()),
          it(Icons.privacy_tip_outlined, 'سياسة الخصوصية', openPolicy),
          if (isOwner) it(Icons.how_to_reg_outlined, 'طلبات التوثيق', verifySheet),
          if (!isOwner && role(me!.u) == null) it(Icons.verified_outlined, 'طلب توثيق', requestVerify),
          it(Icons.manage_accounts_outlined, 'إدارة الحساب', accountSheet),
          const Divider(),
          it(Icons.logout_rounded, 'تسجيل الخروج', confirmLogout),
        ]),
      ),
    );
  }

  void supportSheet({bool report = false}) {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(report ? 'تقديم بلاغ' : 'المساعدة والدعم',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (report) ...[
              Text('لو شفت مستخدم أو منشور أو ريل مخالف: اضغط على ⋮ جنبه واختار "إبلاغ".'),
              const SizedBox(height: 8),
              Text('وللبلاغات التانية أو أي مشكلة، ابعت لنا على الإيميل:'),
            ] else
              Text('لأي استفسار أو مشكلة، تواصل معانا على الإيميل:'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(child: fw.Text(kContactEmail, style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700))),
                IconButton(
                  tooltip: T('نسخ'),
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () {
                    Clipboard.setData(const ClipboardData(text: kContactEmail));
                    Navigator.pop(c);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم النسخ')));
                  },
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  void sheet(String title, List<Widget> Function(BuildContext c, StateSetter st) body) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
        builder: (c) => StatefulBuilder(
          builder: (c, st) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                ...body(c, st),
              ]),
            ),
          ),
        ),
      );

  Future<void> showOnboarding() async {
    if (!mounted || onboarded) return;
    onboarded = true; // مرة واحدة فقط، حتى لو اتقفلت
    save();
    await Navigator.push(context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const OnboardingPage()));
  }

  String inviteText() {
    final u = me!.u;
    final link = kInviteUrl.isEmpty ? '' : '\n$kInviteUrl';
    return isEn ? 'Join me on ORX Chat! Find me: @$u$link' : 'انضم لي على ORX Chat! ابحث عني: @$u$link';
  }

  void inviteSheet() => sheet('دعوة صديق', (c, st) {
        final cs = Theme.of(context).colorScheme;
        final text = inviteText();
        return [
          const Text('انسخ الرسالة وابعتها لأصحابك على أي تطبيق.'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
            child: SelectableText(text, style: const TextStyle(fontSize: 15, height: 1.5)),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (mounted) {
                Navigator.pop(context);
                snack('تم نسخ رسالة الدعوة');
              }
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('نسخ الرسالة'),
          ),
        ];
      });

  Future<void> openAi() async {
    if (me == null || !netReady || !await cloud.ensure()) {
      snack('ORX AI يحتاج اتصالاً بالإنترنت وحساباً مسجّلاً');
      return;
    }
    if (!mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AiChatPage(cloud: cloud)));
  }

  Widget aiTile() {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Material(
        color: dark ? kNavyCard : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openAi,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [kBubbleA, kBubbleB])),
                child: const Icon(Icons.auto_awesome, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('ORX AI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text('مساعدك الذكي للكتابة والتلخيص والأفكار', style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> openCommunities() async {
    if (me == null || !netReady || !await cloud.ensure()) {
      snack('المجتمعات تحتاج اتصالاً بالإنترنت وحساباً مسجّلاً');
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunitiesPage(cloud: cloud, meU: me!.u, blocked: blocked, onSnack: snack, onBlock: blockUser),
      ),
    );
  }

  void plusSheet() => sheet('ORX Plus', (c, st) => [
        fw.Text(isPlus ? 'اشتراكك في ORX Plus مفعّل' : 'ORX Plus: مميزات إضافية لحسابك',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        if (isPlus && plusUntil != null)
          fw.Text('ينتهي في ${plusUntil!.year}-${plusUntil!.month.toString().padLeft(2, '0')}-${plusUntil!.day.toString().padLeft(2, '0')}'),
        const SizedBox(height: 10),
        const ListTile(leading: Icon(Icons.auto_awesome), title: Text('شارة ORX Plus بجانب اسمك')),
        const ListTile(leading: Icon(Icons.trending_up_rounded), title: Text('أولوية لمنشوراتك في الاكتشاف (3 أيام من نشرها)')),
        const ListTile(leading: Icon(Icons.palette_outlined), title: Text('ألوان حصرية للتطبيق')),
        const SizedBox(height: 6),
        if (!isPlus) fw.Text('للاشتراك تواصل معنا على: $kContactEmail'),
      ]);

  static const _notifCh = MethodChannel('orx/notif');

  Future<void> openChannel(String id) async {
    try {
      final ok = await _notifCh.invokeMethod<bool>('openChannel', {'id': id});
      if (ok != true && mounted) snack('تعذر فتح إعدادات الصوت');
    } catch (_) {
      if (mounted) snack('تعذر فتح إعدادات الصوت');
    }
  }

  void soundSheet() => sheet('أصوات الإشعارات', (c, st) => [
        const Text('لكل نوع إشعار قناة مستقلة بصوتها. اضغط على أي نوع لتغيير صوته أو اهتزازه من إعدادات أندرويد.'),
        const SizedBox(height: 8),
        ListTile(
          leading: const Icon(Icons.chat_bubble_outline_rounded),
          title: const Text('الرسائل (ORX Pulse)'),
          onTap: () => openChannel('orx_messages_v1'),
        ),
        ListTile(
          leading: const Icon(Icons.person_add_alt_1_outlined),
          title: const Text('طلبات المتابعة (ORX Request)'),
          onTap: () => openChannel('orx_requests_v1'),
        ),
        ListTile(
          leading: const Icon(Icons.favorite_border_rounded),
          title: const Text('التفاعلات والتعليقات (ORX Soft)'),
          onTap: () => openChannel('orx_activity_v1'),
        ),
      ]);

  void themeSheet() => sheet('المظهر', (c, st) => [
        const Text('لون التطبيق'),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 14, children: [
          for (var i = 0; i < accents.length; i++)
            GestureDetector(
              onTap: () {
                if (i >= kPlusFrom && !isPlus) {
                  snack('هذا اللون لمشتركي ORX Plus');
                  return;
                }
                accentIdx.value = i;
                save();
                st(() {});
              },
              child: CircleAvatar(
                radius: 20,
                backgroundColor: accents[i],
                child: accentIdx.value == i
                    ? const Icon(Icons.check, color: Colors.white)
                    : (i >= kPlusFrom && !isPlus ? const Icon(Icons.lock_outline, size: 16, color: Colors.white) : null),
              ),
            ),
        ]),
        const SizedBox(height: 20),
        const Text('الوضع'),
        const SizedBox(height: 8),
        SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('تلقائي')),
            ButtonSegment(value: ThemeMode.light, label: Text('فاتح')),
            ButtonSegment(value: ThemeMode.dark, label: Text('داكن')),
          ],
          selected: {themeMode.value},
          onSelectionChanged: (v) {
            themeMode.value = v.first;
            save();
            st(() {});
          },
        ),
      ]);

  void langSheet() => sheet('اللغة', (c, st) => [
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 'ar', label: fw.Text('العربية')),
            ButtonSegment(value: 'en', label: fw.Text('English')),
          ],
          selected: {langCode.value},
          onSelectionChanged: (v) {
            langCode.value = v.first;
            save();
            st(() {});
          },
        ),
      ]);

  void privacySheet() => sheet('خصوصية الحساب', (c, st) => [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.public_rounded), label: Text('حساب عام')),
            ButtonSegment(value: true, icon: Icon(Icons.lock_outline_rounded), label: Text('حساب خاص')),
          ],
          selected: {isPrivate},
          onSelectionChanged: (v) {
            setState(() => isPrivate = v.first);
            save();
            st(() {});
            setProfileFlag({'is_private': v.first});
          },
        ),
        const SizedBox(height: 10),
        Text(
            isPrivate
                ? 'الناس بتطلب متابعتك وانت بتوافق، ومنشوراتك وقصصك تظهر للمتابعين المقبولين بس'
                : 'أي حد يقدر يتابعك مباشرة ويشوف منشوراتك وقصصك',
            style: TextStyle(color: Theme.of(c).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('إظهار حالة الاتصال'),
          subtitle: const Text('متصل الآن وآخر ظهور. لو قفلتها مش هتشوف حالة الناس كمان'),
          value: showStatus,
          onChanged: (v) {
            setState(() => showStatus = v);
            save();
            st(() {});
            setProfileFlag({'show_status': v});
          },
        ),
      ]);

  void chatSheet() => sheet('الدردشة عبر الإنترنت', (c, st) => [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('الدردشة عبر الإنترنت'),
          subtitle: const Text('لو قفلتها، الرسائل بتتبعت بس لما تكونوا قريبين من بعض (بلوتوث)'),
          value: chatNet,
          onChanged: (v) {
            setState(() => chatNet = v);
            save();
            st(() {});
          },
        ),
      ]);

  void accountSheet() => sheet('إدارة الحساب', (c, st) => [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.restart_alt_rounded),
          title: const Text('إعادة ضبط التطبيق'),
          onTap: () {
            Navigator.pop(c);
            confirmReset();
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.delete_forever_rounded, color: Theme.of(c).colorScheme.error),
          title: Text('حذف الحساب', style: TextStyle(color: Theme.of(c).colorScheme.error)),
          onTap: () {
            Navigator.pop(c);
            confirmDelete();
          },
        ),
      ]);

  void openNet(String url) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
            body: Center(child: InteractiveViewer(child: Image.network(url))),
          ),
        ),
      );

  Widget postCard(Post p, {VoidCallback? refresh}) {
    final cs = Theme.of(context).colorScheme;
    final pr = prof(p.from);
    final liked = myLikes.contains(p.id);
    final ok = p.img != null && File(p.img!).existsSync();
    final cap = (p.text ?? '').trim();
    final waiting = Container(
      height: 180,
      width: double.infinity,
      color: cs.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.image_rounded, size: 36, color: cs.onSurfaceVariant),
        const SizedBox(height: 6),
        Text('الصورة بتتحمل لما تتصل بصاحبها', style: TextStyle(color: cs.onSurfaceVariant)),
      ]),
    );
    Widget media;
    if (!p.im) {
      media = cap.isEmpty
          ? const SizedBox.shrink()
          : Container(
              width: double.infinity,
              color: p.color,
              padding: const EdgeInsets.all(28),
              constraints: const BoxConstraints(minHeight: 160),
              alignment: Alignment.center,
              child: fw.Text(cap,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
            );
    } else if (ok) {
      media = GestureDetector(
        onTap: () => openImg(p.img!),
        child: Image.file(File(p.img!), width: double.infinity, fit: BoxFit.cover),
      );
    } else if (p.ip != null) {
      final url = pubUrl(p.ip!);
      media = GestureDetector(
        onTap: () => openNet(url),
        child: Image.network(
          url,
          width: double.infinity,
          fit: BoxFit.cover,
          loadingBuilder: (c, w, pg) => pg == null
              ? w
              : Container(height: 220, alignment: Alignment.center, child: const CircularProgressIndicator()),
          errorBuilder: (c, e, s) => waiting,
        ),
      );
    } else {
      media = waiting;
    }
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: cs.surfaceContainerLow, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (p.rby != null)
          InkWell(
            onTap: () => openProf(p.rby!),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: Row(children: [
                Icon(Icons.repeat_rounded, size: 16, color: cs.primary),
                const SizedBox(width: 6),
                Flexible(
                  child: fw.Text(p.rby == me!.u ? 'Relayed by you' : 'Relayed by @${p.rby}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.primary)),
                ),
              ]),
            ),
          ),
        if ((p.rnote ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            child: fw.Text(p.rnote!, style: const TextStyle(fontSize: 15)),
          ),
        InkWell(
          onTap: refresh == null ? () => openProf(p.from) : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              pAv(p.from, r: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  nm(p.from, pName(p.from), st: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(ago(p.at), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  friendTag(p.from),
                ]),
              ),
              if (p.from == me!.u)
                IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => delPost(p, refresh != null))
              else
                userMenu(p.from, postId: p.id),
            ]),
          ),
        ),
        media,
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Row(children: [
            IconButton(
              icon: SparkIcon(liked: liked, size: 26),
              onPressed: () {
                toggleLike(p);
                refresh?.call();
              },
            ),
            Text('${p.likes.length}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(width: 4),
            IconButton(icon: const Icon(Icons.mode_comment_outlined), onPressed: () => showComments(p)),
            Text('${ccount[p.id] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Relay',
              icon: Icon(Icons.repeat_rounded, color: relayed(p) ? cs.primary : null),
              onPressed: () => relayMenu(p, refresh: refresh),
            ),
            Text('${relayers[p.id]?.length ?? 0}',
                style: TextStyle(fontWeight: FontWeight.w700, color: relayed(p) ? cs.primary : null)),
            const SizedBox(width: 4),
            IconButton(icon: const Icon(Icons.share_rounded), onPressed: () => sharePost(p)),
            if (p.from == me!.u) ...[
              const SizedBox(width: 4),
              const OrxEye(size: 20),
              const SizedBox(width: 4),
              Text('${vcount[p.id] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ]),
        ),
        if (p.im && cap.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: fw.Text.rich(TextSpan(children: [
              TextSpan(text: '${pr.n}  ', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: cap),
            ])),
          )
        else
          const SizedBox(height: 8),
      ]),
    );
  }

  void showPost(Post p) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (c) => StatefulBuilder(
          builder: (c, st) => SafeArea(
            child: SingleChildScrollView(child: postCard(p, refresh: () => st(() {}))),
          ),
        ),
      );

  Widget feedTabs() {
    final cs = Theme.of(context).colorScheme;
    const names = ['لك', 'أتابعهم', 'الأصدقاء'];
    return Row(children: [
      for (var i = 0; i < 3; i++)
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => feedTab = i),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Text(names[i],
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: feedTab == i ? FontWeight.w800 : FontWeight.w500,
                        color: feedTab == i ? cs.primary : cs.onSurfaceVariant)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 3,
                width: feedTab == i ? 30 : 0,
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: feedTab == i ? [BoxShadow(color: cs.primary.withOpacity(0.7), blurRadius: 8)] : null,
                ),
              ),
            ]),
          ),
        ),
    ]);
  }

  Future<void> notifSheet() async {
    await loadNotifs();
    if (!mounted) return;
    String ago2(String iso) {
      final d = DateTime.tryParse(iso)?.toLocal();
      return d == null ? '' : T(ago(d));
    }

    final empty0 = reqIn.isEmpty && notifs.isEmpty;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * .6,
        child: Column(children: [
          Text(T('الإشعارات'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Expanded(
            child: empty0
                ? empty(Icons.notifications_none_rounded, T('مفيش إشعارات'),
                    T('إشعارات المتابعات هتظهر هنا'))
                : ListView(children: [
                    if (reqIn.isNotEmpty)
                      ListTile(
                        leading: const Icon(Icons.person_add_alt_1_rounded),
                        title: fw.Text(isEn ? '${reqIn.length} follow request(s)' : '${reqIn.length} طلب متابعة جديد'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.pop(context);
                          openPeople('requests');
                        },
                      ),
                    for (final n in notifs)
                      ListTile(
                        leading: Icon(n['kind'] == 'unfollow' ? Icons.person_remove_alt_1_rounded : Icons.person_add_alt_1_rounded,
                            color: n['is_read'] == true ? null : Theme.of(context).colorScheme.primary),
                        title: fw.Text(n['kind'] == 'unfollow'
                            ? (isEn ? '@${n['from_u']} unfollowed you' : '@${n['from_u']} ألغى متابعتك')
                            : (n['kind'] == 'request'
                                ? (isEn ? '@${n['from_u']} requested to follow you' : '@${n['from_u']} طلب متابعتك')
                                : (isEn ? '@${n['from_u']} started following you' : '@${n['from_u']} بدأ بمتابعتك'))),
                        subtitle: fw.Text(ago2('${n['created_at']}')),
                        onTap: () {
                          Navigator.pop(context);
                          openProf(n['from_u'] as String);
                        },
                      ),
                  ]),
          ),
        ]),
      ),
    );
    markNotifsRead();
  }

  void searchSheet() {
    final q = TextEditingController();
    var srvUs = <String>[];
    var srvPs = <Post>[];
    var busy = false;
    Timer? deb;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        final t = q.text.trim().toLowerCase();
        void run(String t) {
          deb?.cancel();
          if (t.length < 2) {
            setS(() {
              srvUs = [];
              srvPs = [];
              busy = false;
            });
            return;
          }
          deb = Timer(const Duration(milliseconds: 400), () async {
            if (!netReady || !await cloud.ensure()) return;
            final k = t.replaceAll(RegExp(r'[,()*%\\]'), '');
            if (k.length < 2) return;
            setS(() => busy = true);
            final e = Uri.encodeComponent(k);
            final rs = await Future.wait([
              cloud.rest('GET', '/rest/v1/profiles?or=(u.ilike.*$e*,n.ilike.*$e*)&select=u,n,av,is_private&limit=20'),
              cloud.rest('GET',
                  '/rest/v1/posts?kind=eq.post&body=ilike.*$e*&select=*&order=created_at.desc&limit=12'),
            ]);
            if (q.text.trim().toLowerCase() != t) return;
            final us = <String>[];
            if (rs[0].$1 == 200 && rs[0].$2 is List) {
              for (final x in rs[0].$2 as List) {
                final m = Map.from(x as Map);
                final u = m['u'] as String;
                if (u == me?.u || blocked.contains(u)) continue;
                pinfo[u] = m;
                us.add(u);
              }
            }
            final ps = <Post>[];
            if (rs[1].$1 == 200 && rs[1].$2 is List) {
              for (final x in rs[1].$2 as List) {
                final pp = rowToPost(Map.from(x as Map));
                if (pp != null && !blocked.contains(pp.from)) ps.add(pp);
              }
              loadInfo({for (final pp in ps) pp.from});
            }
            if (!mounted) return;
            setS(() {
              srvUs = us;
              srvPs = ps;
              busy = false;
            });
          });
        }

        final local = t.isEmpty
            ? <String>[]
            : contacts.values
                .where((p) => p.u != me?.u && !blocked.contains(p.u) && (p.u.toLowerCase().contains(t) || p.n.toLowerCase().contains(t)))
                .map((p) => p.u)
                .toList();
        final users = <String>{...local, ...srvUs}.take(20).toList();
        final seen = <String>{};
        final ps = t.isEmpty
            ? <Post>[]
            : [
                ...srvPs,
                ...[...posts, ...explore].where((p) => p.kind == 'post' && (p.text ?? '').toLowerCase().contains(t))
              ].where((p) => !blocked.contains(p.from) && seen.add(p.id)).take(15).toList();
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
            child: SizedBox(
              height: MediaQuery.of(c).size.height * 0.7,
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    controller: q,
                    autofocus: true,
                    onChanged: (v) {
                      setS(() {});
                      run(v.trim().toLowerCase());
                    },
                    decoration: fld(c, hint: 'ابحث عن أشخاص ومنشورات...', icon: Icons.search_rounded),
                  ),
                ),
                if (busy) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: ListView(children: [
                    for (final u in users)
                      ListTile(
                        leading: pAv(u, r: 20),
                        title: nm(u, pName(u)),
                        subtitle: Text('\u200e@$u'),
                        trailing: pinfo[u]?['is_private'] == true ? const Icon(Icons.lock_outline_rounded, size: 18) : null,
                        onTap: () {
                          Navigator.pop(c);
                          openProf(u);
                        },
                      ),
                    for (final p in ps)
                      ListTile(
                        leading: const Icon(Icons.article_outlined),
                        title: fw.Text(p.text ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: fw.Text(pName(p.from)),
                        onTap: () {
                          Navigator.pop(c);
                          showPost(p);
                        },
                      ),
                    if (t.isNotEmpty && !busy && users.isEmpty && ps.isEmpty)
                      Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('مفيش نتايج'))),
                  ]),
                ),
              ]),
            ),
          ),
        );
      }),
    ).whenComplete(() {
      deb?.cancel();
      q.dispose();
    });
  }

  Widget feed() {
    final cs = Theme.of(context).colorScheme;
    final base = exploreTab
        ? explore.where((p) => !blocked.contains(p.from)).toList()
        : posts.where((p) => p.kind == 'post' && !blocked.contains(p.from) && (p.from == me!.u || (feedTab == 2 ? (following.contains(p.from) && followers.contains(p.from)) : following.contains(p.from)))).toList();
    final l = [...base, if (!exploreTab) ...relayEntries(base)]
      ..sort((a, b) {
        if (exploreTab) {
          final pa = plusBoost(a), pb = plusBoost(b);
          if (pa != pb) return pa ? -1 : 1;
        }
        return (b.rat ?? b.at).compareTo(a.rat ?? a.at);
      });
    final sug = contacts.values.where((p) => p.u != me!.u && !blocked.contains(p.u) && !following.contains(p.u)).toList();
    return RefreshIndicator(
      onRefresh: pullSocial,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Material(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: newPost,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(children: [
                    av(me!.a, r: 18),
                    const SizedBox(width: 12),
                    Expanded(child: Text('اكتب منشور جديد...', style: TextStyle(color: cs.onSurfaceVariant))),
                    Icon(Icons.add_photo_alternate_outlined, color: cs.primary),
                    const SizedBox(width: 6),
                  ]),
                ),
              ),
            ),
          ),
          feedTabs(),
          if (!exploreTab && sug.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text('اقتراحات للمتابعة', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            SizedBox(
              height: 100,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                children: [for (final p in sug) ring(p.n, av(p.a), () => openProf(p.u), true)],
              ),
            ),
          ],
          if (l.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: exploreTab
                  ? empty(Icons.explore_outlined, 'مفيش حاجة للاكتشاف لسه', 'اسحب لتحت للتحديث')
                  : empty(Icons.dynamic_feed_outlined, 'مفيش منشورات لسه',
                      'تابع ناس من ملفاتهم الشخصية أو انشر أول منشور ليك',
                      action: FilledButton.icon(
                          onPressed: newPost,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text('منشور جديد'))),
            ),
          for (final p in l)
            ViewMark(
              key: ValueKey('v${p.id}'),
              onSeen: () {
                if (p.srv) markViewed('post', p.id, p.from);
              },
              child: postCard(p),
            ),
        ],
      ),
    );
  }

  Widget stat(String label, int n, VoidCallback? onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              Text('$n', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(label,
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
        ),
      );

  Widget thumb(Post x) {
    final ok = x.img != null && File(x.img!).existsSync();
    final plain = Container(
      color: x.color,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(6),
      child: x.kind == 'reel'
          ? const Icon(Icons.play_circle_outline, color: Colors.white, size: 36)
          : (x.im
              ? const Icon(Icons.image_rounded, color: Colors.white70)
              : fw.Text(x.text ?? '',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
    );
    Widget child;
    if (x.kind == 'reel' && x.ip != null) {
      child = ReelCover(pubUrl(x.ip!), x.cms ?? 500, x.ctxt ?? '', x.color, key: ValueKey('cv${x.id}_${x.cms}_${x.ctxt}'));
    } else if (ok) {
      child = Image.file(File(x.img!), fit: BoxFit.cover);
    } else if (x.im && x.ip != null) {
      child = Image.network(pubUrl(x.ip!), fit: BoxFit.cover, errorBuilder: (c, e, s) => plain);
    } else {
      child = plain;
    }
    return GestureDetector(
      onTap: () => x.kind == 'reel' ? openReels(x) : showPost(x),
      child: Stack(fit: StackFit.expand, children: [
        child,
        if (x.kind == 'reel')
          const PositionedDirectional(
              top: 6, end: 6, child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22)),
      ]),
    );
  }

  static const kProCats = <String, String>{
    'creator': 'صانع محتوى',
    'business': 'نشاط تجاري',
    'sports': 'رياضة',
    'music': 'موسيقى',
    'tech': 'تقنية',
    'art': 'فن وتصميم',
    'education': 'تعليم',
    'entertainment': 'ترفيه',
  };

  String? catOf(String u) => u == me?.u ? myCat : pcat[u];

  Future<void> loadCats(Iterable<String> us) async {
    final need = us.where((u) => u != me?.u).toSet();
    if (need.isEmpty || !netReady || !await cloud.ensure()) return;
    try {
      final r = await cloud.rest('GET', '/rest/v1/profiles?u=in.(${need.map(enc).join(',')})&select=u,category&limit=500');
      if (r.$1 != 200 || r.$2 is! List || !mounted) return;
      setState(() {
        for (final x in r.$2 as List) {
          final c = (x as Map)['category'] as String?;
          if (c == null) {
            pcat.remove(x['u']);
          } else {
            pcat[x['u'] as String] = c;
          }
        }
      });
    } catch (_) {}
  }

  Future<void> loadPro() async {
    if (me == null || !netReady || !await cloud.ensure()) return;
    try {
      final r = await cloud.rest('GET', '/rest/v1/profiles?u=eq.${enc(me!.u)}&select=category&limit=1');
      if (r.$1 == 200 && r.$2 is List && (r.$2 as List).isNotEmpty && mounted) {
        setState(() => myCat = ((r.$2 as List).first as Map)['category'] as String?);
      }
      if (myCat != null) {
        final s2 = await cloud.rest('POST', '/rest/v1/rpc/profile_stats', body: {});
        if (s2.$1 == 200 && s2.$2 is List && (s2.$2 as List).isNotEmpty && mounted) {
          final m = (s2.$2 as List).first as Map;
          setState(() {
            proVisits = (m['visits_30d'] as num?)?.toInt() ?? 0;
            proVisitors = (m['visitors_30d'] as num?)?.toInt() ?? 0;
            proVisitsAll = (m['visits_all'] as num?)?.toInt() ?? 0;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> setCat(String? key) async {
    final r = await cloud.rest('POST', '/rest/v1/rpc/set_profile_category', body: {'p_cat': key});
    if (!mounted) return;
    if (r.$1 >= 200 && r.$1 < 300) {
      setState(() => myCat = key);
      snack(key == null ? 'رجع حسابك شخصي' : 'تم تحويل حسابك إلى حساب احترافي');
      loadPro();
    } else {
      snack('تعذر تغيير التخصص');
    }
  }

  void proSheet() => sheet('تخصص الحساب', (c, st) => [
        const Text('اختر تخصص صفحتك لتظهر للناس وتشوف إحصائيات المشاهدات والزيارات.'),
        const SizedBox(height: 6),
        for (final e in kProCats.entries)
          ListTile(
            leading: Icon(myCat == e.key ? Icons.radio_button_checked : Icons.radio_button_off),
            title: Text(e.value),
            onTap: () {
              Navigator.pop(context);
              setCat(e.key);
            },
          ),
        ListTile(
          leading: Icon(myCat == null ? Icons.radio_button_checked : Icons.radio_button_off),
          title: const Text('حساب شخصي'),
          onTap: () {
            Navigator.pop(context);
            setCat(null);
          },
        ),
      ]);

  Widget proSection() {
    final cs = Theme.of(context).colorScheme;
    if (myCat == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: OutlinedButton.icon(
          onPressed: proSheet,
          icon: const Icon(Icons.insights_outlined),
          label: const Text('التحويل إلى حساب احترافي'),
        ),
      );
    }
    final views = vcount.values.fold<int>(0, (a, b) => a + b) + sviews.values.fold<int>(0, (a, b) => a + b);
    Widget cell(IconData? i, Widget? w, int n, String label) => Expanded(
          child: Column(children: [
            w ?? Icon(i, size: 22, color: cs.primary),
            const SizedBox(height: 4),
            Text('$n', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark ? kNavyCard : cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(children: [
          Row(children: [
            Icon(Icons.insights_rounded, color: cs.primary),
            const SizedBox(width: 8),
            Expanded(child: fw.Text('${T('حساب احترافي')} • ${T(kProCats[myCat] ?? myCat!)}', style: const TextStyle(fontWeight: FontWeight.w800))),
            TextButton(onPressed: proSheet, child: const Text('تغيير')),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            cell(null, OrxEye(size: 22, color: cs.primary), views, 'مشاهدات المحتوى'),
            cell(Icons.touch_app_outlined, null, proVisits, 'زيارات الملف (30 يوم)'),
            cell(Icons.groups_2_outlined, null, proVisitors, 'زوار مختلفون (30 يوم)'),
          ]),
        ]),
      ),
    );
  }

  Widget profileView(String u) {
    final cs = Theme.of(context).colorScheme;
    final mine = u == me!.u;
    final p = prof(u);
    final byId = <String, Post>{};
    for (final x in posts.where((x) => x.from == u)) {
      byId[x.id] = x;
    }
    for (final x in (userPosts[u] ?? <Post>[])) {
      byId.putIfAbsent(x.id, () => x);
    }
    final ps = byId.values.toList()..sort((a, b) => b.at.compareTo(a.at));
    final nFollowers = mine ? followers.length : (stats[u]?[0] ?? 0);
    final nFollowing = mine ? following.length : (stats[u]?[1] ?? 0);
    final isFol = following.contains(u);
    return ListView(padding: const EdgeInsets.only(bottom: 16), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                shape: BoxShape.circle, gradient: LinearGradient(colors: [cs.primary, cs.tertiary])),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, color: cs.surface),
              child: av(p.a, r: 42),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(children: [
              stat('منشورات', ps.length, null),
              stat('متابعون', nFollowers, mine ? () => openPeople('followers') : null),
              stat('يتابع', nFollowing, mine ? () => openPeople('following') : null),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          nm(u, p.n, st: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text('\u200e@$u', style: TextStyle(color: cs.onSurfaceVariant)),
          friendTag(u),
          if (catOf(u) != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.verified_outlined, size: 14, color: cs.primary),
                const SizedBox(width: 4),
                Text(kProCats[catOf(u)] ?? catOf(u)!, style: TextStyle(fontSize: 12, color: cs.primary, fontWeight: FontWeight.w700)),
              ]),
            ),
          if ((p.bio ?? '').isNotEmpty) ...[const SizedBox(height: 6), fw.Text(p.bio!)],
          if (mine) ...[
            const SizedBox(height: 8),
            Row(children: [
              if (netReady)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF22C55E),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: const Color(0xFF22C55E).withOpacity(0.75), blurRadius: 8, spreadRadius: 2)],
                  ),
                )
              else ...[
                Icon(Icons.cloud_off_outlined, size: 16, color: cs.onSurfaceVariant),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(netMsg.isEmpty ? 'جاري الاتصال بالإنترنت...' : netMsg,
                      style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ),
              ],
            ]),
            if (!netReady)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: netDiag,
                  icon: const Icon(Icons.network_check, size: 18),
                  label: const Text('فحص الاتصال'),
                ),
              ),
          ],
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: mine
            ? Row(children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                      onPressed: openProfile,
                      icon: const Icon(Icons.edit_rounded),
                      label: const Text('تعديل الملف')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                      onPressed: newPost,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('منشور جديد')),
                ),
              ])
            : Row(children: [
                Expanded(
                  child: (isFol || pendingOut.contains(u))
                      ? FilledButton.tonal(
                          onPressed: () => toggleFollow(u),
                          child: Text(isFol ? 'إلغاء المتابعة' : 'إلغاء الطلب'))
                      : FilledButton(
                          onPressed: () => toggleFollow(u),
                          child: Text(pinfo[u]?['is_private'] == true ? 'طلب متابعة' : 'متابعة')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      cur = 'p:$u';
                      view = 'chat';
                    }),
                    child: const Text('رسالة'),
                  ),
                ),
              ]),
      ),
      if (mine)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: OutlinedButton.icon(
            onPressed: inviteSheet,
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('مشاركة ملفي ودعوة الأصدقاء'),
          ),
        ),
      if (mine) proSection(),
      const Divider(height: 1),
      if (!mine && !isFol && pinfo[u]?['is_private'] == true)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: empty(Icons.lock_outline_rounded, 'حساب خاص', 'تابع الحساب ده عشان تشوف منشوراته'),
        )
      else if (ps.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: empty(Icons.photo_library_outlined, 'مفيش منشورات',
              mine ? 'انشر أول منشور ليك' : 'لسه ما نشرش حاجة'),
        )
      else
        Padding(
          padding: const EdgeInsets.all(2),
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final x in ps) thumb(x)],
          ),
        ),
    ]);
  }

  // ---------- chat ----------
  Widget recBar(ColorScheme cs) => Row(children: [
        IconButton(
            icon: Icon(Icons.delete_outline_rounded, color: cs.error), onPressed: () => stopRec(send: false)),
        Expanded(
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: cs.errorContainer, borderRadius: BorderRadius.circular(28)),
            child: Row(children: [
              Icon(Icons.fiber_manual_record, color: cs.error, size: 14),
              const SizedBox(width: 8),
              Text(fmt(recSecs), style: TextStyle(fontWeight: FontWeight.w700, color: cs.onErrorContainer)),
              const Spacer(),
              Text('جاري التسجيل...', style: TextStyle(color: cs.onErrorContainer)),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
          icon: const Icon(Icons.send_rounded),
          onPressed: () => stopRec(send: true),
        ),
      ]);

  Widget inputBar(ColorScheme cs) {
    final empty = input.text.trim().isEmpty;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Container(
          decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? kNavyCard : cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(28)),
          child: Row(children: [
            IconButton(
              tooltip: T('إيموجي'),
              icon: Icon(emojiOpen ? Icons.keyboard_rounded : Icons.emoji_emotions_outlined),
              onPressed: () {
                FocusScope.of(context).unfocus();
                setState(() => emojiOpen = !emojiOpen);
              },
            ),
            Expanded(
              child: TextField(
                controller: input,
                minLines: 1,
                maxLines: 5,
                onTap: () {
                  if (emojiOpen) setState(() => emojiOpen = false);
                },
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: T('اكتب رسالة'),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            IconButton(tooltip: T('إرفاق صورة'), icon: const Icon(Icons.attach_file_rounded), onPressed: sendImg),
          ]),
        ),
      ),
      const SizedBox(width: 8),
      IconButton.filled(
        style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: Theme.of(context).brightness == Brightness.dark ? kBubbleA : null),
        icon: Icon(empty ? Icons.mic_rounded : Icons.send_rounded),
        onPressed: empty ? startRec : sendText,
      ),
    ]);
  }

  Widget chat() {
    final cs = Theme.of(context).colorScheme;
    final l = msgs.where((m) => m.c == cur).toList();
    if (cur != null) markRead(cur!);
    return Column(children: [
      Expanded(
        child: l.isEmpty
            ? empty(Icons.waving_hand_outlined, 'ابدأ المحادثة', 'ابعت أول رسالة 👋')
            : ListView(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                children: [for (final m in l.reversed) bubble(m)],
              ),
      ),
      if (emojiOpen && !recording) emojiPanel(cs),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: recording ? recBar(cs) : inputBar(cs),
        ),
      ),
    ]);
  }

  Widget voice(Msg m, Color fg) {
    final on = playing == m.i;
    final sd0 = m.i.codeUnits.fold(0, (a, b) => a + b);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      InkWell(
        customBorder: const CircleBorder(),
        onTap: () => togglePlay(m),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(on ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 36, color: fg),
        ),
      ),
      const SizedBox(width: 6),
      for (var i = 0; i < 22; i++)
        Container(
          width: 3,
          height: 6 + ((sd0 * (i + 3)) % 17).toDouble(),
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
              color: fg.withAlpha(on ? 255 : 150), borderRadius: BorderRadius.circular(2)),
        ),
      const SizedBox(width: 8),
      Icon(Icons.mic_rounded, size: 16, color: fg.withAlpha(180)),
    ]);
  }

  Widget bubble(Msg m) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mine = m.s == me!.u;
    final img = m.img != null;
    final fg = mine ? (dark ? Colors.white : cs.onPrimary) : cs.onSurface;
    final counts = <String, int>{};
    for (final e in m.r.values) {
      counts[e] = (counts[e] ?? 0) + 1;
    }
    return Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            GestureDetector(
              onLongPress: () => msgMenu(m),
              child: Container(
                padding: img ? const EdgeInsets.all(4) : const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: mine ? null : (dark ? kNavyCard : cs.surfaceContainerHigh),
                  gradient: mine
                      ? LinearGradient(
                          colors: dark ? const [kBubbleA, kBubbleB] : [cs.primary, Color.lerp(cs.primary, cs.tertiary, 0.55)!],
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd)
                      : null,
                  borderRadius: BorderRadiusDirectional.only(
                    topStart: const Radius.circular(20),
                    topEnd: const Radius.circular(20),
                    bottomStart: Radius.circular(mine ? 5 : 20),
                    bottomEnd: Radius.circular(mine ? 20 : 5),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!mine && cur!.startsWith('g:'))
                      Padding(
                        padding: EdgeInsets.only(bottom: 3, left: img ? 8 : 0, right: img ? 8 : 0, top: img ? 4 : 0),
                        child: nm(m.s, prof(m.s).n,
                            st: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: cs.primary)),
                      ),
                    if (m.aud != null)
                      voice(m, fg)
                    else if (img)
                      GestureDetector(
                        onTap: () => openImg(m.img!),
                        child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.file(File(m.img!))),
                      )
                    else
                      fw.Text(m.t ?? '', style: TextStyle(fontSize: 16, height: 1.35, color: fg)),
                    Padding(
                      padding: EdgeInsets.only(top: 2, left: img ? 6 : 0, right: img ? 6 : 0, bottom: img ? 2 : 0),
                      child: fw.Text(msgTime(m.i), style: TextStyle(fontSize: 10, color: fg.withAlpha(170))),
                    ),
                  ],
                ),
              ),
            ),
            if (counts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Wrap(spacing: 4, children: [
                  for (final e in counts.entries)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Text('${e.key}${e.value > 1 ? ' ${e.value}' : ''}', style: const TextStyle(fontSize: 13)),
                    ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}


class SparkIcon extends StatelessWidget {
  final bool liked;
  final double size;
  final Color? off;
  const SparkIcon({super.key, required this.liked, this.size = 24, this.off});

  @override
  Widget build(BuildContext context) {
    const on = Color(0xFFFFC400);
    final offc = off ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: liked ? 1 : 0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOut,
      builder: (c, t, _) {
        final g = t.clamp(0.0, 1.0);
        return Transform.scale(
          scale: 1 + 0.35 * sin(g * pi),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: g > 0 ? [BoxShadow(color: on.withOpacity(0.6 * g), blurRadius: 16 * g, spreadRadius: 2 * g)] : null,
            ),
            child: OrxBolt(size: size, color: Color.lerp(offc, on, g)!, filled: liked),
          ),
        );
      },
    );
  }
}


class ReelCover extends StatefulWidget {
  final String url, text;
  final int ms;
  final Color color;
  const ReelCover(this.url, this.ms, this.text, this.color, {super.key});
  @override
  State<ReelCover> createState() => _ReelCoverState();
}

class _ReelCoverState extends State<ReelCover> {
  VideoPlayerController? c;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final k = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      c = k;
      await k.initialize();
      final mx = k.value.duration.inMilliseconds;
      await k.seekTo(Duration(milliseconds: widget.ms.clamp(0, mx > 0 ? mx : 0)));
      if (mounted) setState(() => ready = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = c;
    return Stack(fit: StackFit.expand, children: [
      if (ready && k != null)
        FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(width: k.value.size.width, height: k.value.size.height, child: VideoPlayer(k)),
        )
      else
        Container(color: widget.color, alignment: Alignment.center, child: const Icon(Icons.play_circle_outline, color: Colors.white, size: 36)),
      if (widget.text.isNotEmpty)
        Center(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: fw.Text(widget.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13, shadows: [Shadow(blurRadius: 6, color: Colors.black)])),
          ),
        ),
    ]);
  }
}

class CoverEditor extends StatefulWidget {
  final String url, text;
  final int ms;
  const CoverEditor(this.url, this.ms, this.text, {super.key});
  @override
  State<CoverEditor> createState() => _CoverEditorState();
}

class _CoverEditorState extends State<CoverEditor> {
  late final VideoPlayerController c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  late final TextEditingController t = TextEditingController(text: widget.text);
  bool ready = false;
  double pos = 0;

  @override
  void initState() {
    super.initState();
    pos = widget.ms.toDouble();
    c.initialize().then((_) async {
      if (!mounted) return;
      final mx = c.value.duration.inMilliseconds.toDouble();
      pos = pos.clamp(0.0, mx);
      await c.seekTo(Duration(milliseconds: pos.toInt()));
      if (mounted) setState(() => ready = true);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    c.dispose();
    t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mx = ready ? c.value.duration.inMilliseconds.toDouble() : 1.0;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 300,
              child: AspectRatio(
                aspectRatio: ready ? c.value.aspectRatio : 9 / 16,
                child: Stack(fit: StackFit.expand, children: [
                  if (ready) VideoPlayer(c) else const Center(child: CircularProgressIndicator()),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: t,
                    builder: (_, v, __) => v.text.trim().isEmpty
                        ? const SizedBox.shrink()
                        : Center(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: fw.Text(v.text.trim(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18, shadows: [Shadow(blurRadius: 6, color: Colors.black)])),
                            ),
                          ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            const Text('اسحب لاختيار لقطة الغلاف'),
            Slider(
              value: pos.clamp(0.0, mx),
              min: 0,
              max: mx,
              onChanged: ready ? (v) => setState(() => pos = v) : null,
              onChangeEnd: ready ? (v) => c.seekTo(Duration(milliseconds: v.toInt())) : null,
            ),
            TextField(controller: t, maxLength: 40, decoration: InputDecoration(labelText: T('نص على الغلاف'))),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: ready ? () => Navigator.pop(context, (pos.toInt(), t.text.trim())) : null,
                child: const Text('حفظ'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// =====================================================================
// ORX Communities
// =====================================================================
const kCommCats = <String, String>{
  'sports': 'رياضة وكرة القدم',
  'gaming': 'ألعاب',
  'tech': 'تقنية',
  'photography': 'تصوير',
  'music': 'موسيقى',
  'fitness': 'لياقة',
  'fashion': 'أزياء',
  'entertainment': 'ترفيه',
};
const kCommTags = <String, String>{
  'football': 'كرة القدم',
  'sports': 'رياضة',
  'gaming': 'ألعاب',
  'tech': 'تقنية',
  'ai': 'ذكاء اصطناعي',
  'photography': 'تصوير',
  'music': 'موسيقى',
  'fitness': 'لياقة',
  'fashion': 'أزياء',
  'movies': 'أفلام',
  'art': 'فن',
  'travel': 'سفر',
};

class Comm {
  final String id, name, category;
  final String? description, avatar, rules;
  final List<String> interests;
  final bool isPrivate;
  int members;
  String? myStatus, myRole;
  Comm({
    required this.id,
    required this.name,
    required this.category,
    this.description,
    this.avatar,
    this.rules,
    this.interests = const [],
    this.isPrivate = false,
    this.members = 0,
    this.myStatus,
    this.myRole,
  });
  factory Comm.fromJson(Map j) => Comm(
        id: j['id'] as String,
        name: j['name'] as String,
        category: (j['category'] ?? 'sports') as String,
        description: j['description'] as String?,
        avatar: j['avatar'] as String?,
        rules: j['rules'] as String?,
        interests: [for (final x in (j['interests'] as List? ?? const [])) x.toString()],
        isPrivate: j['is_private'] == true,
        members: (j['member_count'] as num?)?.toInt() ?? 0,
        myStatus: j['my_status'] as String?,
        myRole: j['my_role'] as String?,
      );
  bool get isMember => myStatus == 'active';
  bool get isPending => myStatus == 'pending';
  bool get isMod => isMember && (myRole == 'owner' || myRole == 'moderator');
  bool get isOwner => isMember && myRole == 'owner';
  bool get canView => !isPrivate || isMember;
}

String _cErr(dynamic b) {
  final s = b is Map ? '${b['message'] ?? ''} ${b['code'] ?? ''} ${b['details'] ?? ''}' : '$b';
  if (s.contains('limit_reached')) return 'وصلت للحد الأقصى: 5 مجتمعات كمالك';
  if (s.contains('communities_name_uq') || s.contains('23505') || s.contains('duplicate')) return 'اسم المجتمع مستخدم بالفعل';
  if (s.contains('owner_cannot_leave')) return 'مالك المجتمع لا يمكنه المغادرة، يمكنك حذف المجتمع بدلاً من ذلك';
  if (s.contains('forbidden') || s.contains('row-level security') || s.contains('42501')) return 'ليست لديك صلاحية لهذا الإجراء';
  return 'حدث خطأ، حاول مرة أخرى';
}

Future<String?> _pickImagePath(double maxW) async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: maxW, imageQuality: 75);
  return f?.path;
}

Future<String?> _uploadImage(Cloud cloud, String path) async {
  if (!await cloud.ensure()) return null;
  final p = 'c/${cloud.uid}_${DateTime.now().microsecondsSinceEpoch}.jpg';
  final ok = await cloud.upload(p, await File(path).readAsBytes(), 'image/jpeg');
  return ok ? p : null;
}

class _CAvatar extends StatelessWidget {
  final String? path;
  final String name;
  final double r;
  const _CAvatar(this.path, this.name, {this.r = 24});
  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    return CircleAvatar(
      radius: r,
      backgroundColor: cs.primary.withAlpha(46),
      backgroundImage: path == null ? null : NetworkImage('$sbUrl/storage/v1/object/public/orx/$path'),
      child: path == null
          ? fw.Text(name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase(),
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800, fontSize: r * .8))
          : null,
    );
  }
}

Future<void> _report(BuildContext context, Cloud cloud, String meU, String cid,
    {required String type, required String target, required String id, required void Function(String) onSnack}) async {
  const reasons = ['محتوى مسيء أو كراهية', 'تحرش أو تنمر', 'محتوى مزعج أو إعلانات', 'معلومات مضللة', 'سبب آخر'];
  final r = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: const Text('سبب الإبلاغ'),
      children: [
        for (final x in reasons) SimpleDialogOption(onPressed: () => Navigator.pop(c, x), child: Text(x)),
      ],
    ),
  );
  if (r == null) return;
  final res = await cloud.rest('POST', '/rest/v1/reports',
      headers: {'Prefer': 'return=minimal'},
      body: {'reporter': meU, 'target': target, 'post_id': id, 'reason': r, 'details': 'community:$cid:$type'});
  onSnack(res.$1 >= 200 && res.$1 < 300 ? 'تم إرسال البلاغ، شكراً لك' : 'تعذر إرسال البلاغ');
}

Future<bool?> showInterestsSheet(BuildContext context, Cloud cloud, void Function(String) onSnack) async {
  final r = await cloud.rest('GET', '/rest/v1/user_interests?select=interests&limit=1');
  final sel = <String>{};
  if (r.$1 == 200 && r.$2 is List && (r.$2 as List).isNotEmpty) {
    for (final x in ((r.$2 as List).first as Map)['interests'] as List) {
      sel.add(x.toString());
    }
  }
  if (!context.mounted) return null;
  var busy = false;
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, st) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('اختر من 3 إلى 5 اهتمامات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            const Text('نستخدمها لاقتراح مجتمعات تناسبك.'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in kCommTags.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: sel.contains(e.key),
                    onSelected: (v) {
                      if (v && sel.length >= 5) {
                        onSnack('الحد الأقصى 5 اهتمامات');
                        return;
                      }
                      st(() {
                        if (v) {
                          sel.add(e.key);
                        } else {
                          sel.remove(e.key);
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: busy || sel.length < 3
                    ? null
                    : () async {
                        st(() => busy = true);
                        final res = await cloud.rest('POST', '/rest/v1/user_interests?on_conflict=uid',
                            headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'},
                            body: {'interests': sel.toList(), 'updated_at': DateTime.now().toUtc().toIso8601String()});
                        if (res.$1 >= 200 && res.$1 < 300) {
                          if (c.mounted) Navigator.pop(c, true);
                        } else {
                          st(() => busy = false);
                          onSnack(_cErr(res.$2));
                        }
                      },
                child: const Text('حفظ'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------- discovery ----------------------------
class CommunitiesPage extends StatefulWidget {
  final Cloud cloud;
  final String meU;
  final Set<String> blocked;
  final void Function(String) onSnack, onBlock;
  const CommunitiesPage(
      {super.key, required this.cloud, required this.meU, required this.blocked, required this.onSnack, required this.onBlock});
  @override
  State<CommunitiesPage> createState() => _CommunitiesPageState();
}

class _CommunitiesPageState extends State<CommunitiesPage> {
  final discoverKey = GlobalKey<_CommFeedState>();
  final mineKey = GlobalKey<_CommFeedState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => checkInterests());
  }

  Future<void> checkInterests() async {
    final r = await widget.cloud.rest('GET', '/rest/v1/user_interests?select=interests&limit=1');
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is List && (r.$2 as List).isEmpty) {
      final saved = await showInterestsSheet(context, widget.cloud, widget.onSnack);
      if (saved == true) discoverKey.currentState?.reload();
    }
  }

  Future<void> editInterests() async {
    final saved = await showInterestsSheet(context, widget.cloud, widget.onSnack);
    if (saved == true) {
      widget.onSnack('تم حفظ اهتماماتك');
      discoverKey.currentState?.reload();
    }
  }

  Future<void> create() async {
    final id = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => CreateCommunityPage(cloud: widget.cloud, onSnack: widget.onSnack)));
    if (id != null && mounted) {
      discoverKey.currentState?.reload();
      mineKey.currentState?.reload();
      open(id);
    }
  }

  Future<void> open(String id) async {
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => CommunityPage(
                cloud: widget.cloud,
                meU: widget.meU,
                cid: id,
                blocked: widget.blocked,
                onSnack: widget.onSnack,
                onBlock: widget.onBlock)));
    discoverKey.currentState?.reload();
    mineKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext c) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('المجتمعات'),
            actions: [IconButton(tooltip: T('اهتماماتي'), icon: const Icon(Icons.tune_rounded), onPressed: editInterests)],
            bottom: const TabBar(tabs: [Tab(child: Text('اكتشف')), Tab(child: Text('مجتمعاتي'))]),
          ),
          body: TabBarView(children: [
            _CommFeed(key: discoverKey, cloud: widget.cloud, mine: false, onOpen: open, onSnack: widget.onSnack, onCreate: create),
            _CommFeed(key: mineKey, cloud: widget.cloud, mine: true, onOpen: open, onSnack: widget.onSnack, onCreate: create),
          ]),
          floatingActionButton: FloatingActionButton.extended(
              onPressed: create, icon: const Icon(Icons.add), label: const Text('إنشاء مجتمع')),
        ),
      );
}

class _CommFeed extends StatefulWidget {
  final Cloud cloud;
  final bool mine;
  final void Function(String) onOpen, onSnack;
  final VoidCallback onCreate;
  const _CommFeed(
      {super.key, required this.cloud, required this.mine, required this.onOpen, required this.onSnack, required this.onCreate});
  @override
  State<_CommFeed> createState() => _CommFeedState();
}

class _CommFeedState extends State<_CommFeed> with AutomaticKeepAliveClientMixin {
  final items = <Comm>[];
  final sc = ScrollController();
  final qc = TextEditingController();
  bool loading = false, error = false, hasMore = true;
  int offset = 0, gen = 0;
  String? cat;
  String q = '';
  Timer? deb;

  @override
  bool get wantKeepAlive => true;
  bool get rec => !widget.mine && q.isEmpty && cat == null;

  @override
  void initState() {
    super.initState();
    sc.addListener(() {
      if (sc.hasClients && sc.position.pixels > sc.position.maxScrollExtent - 300) load();
    });
    load(reset: true);
  }

  @override
  void dispose() {
    deb?.cancel();
    sc.dispose();
    qc.dispose();
    super.dispose();
  }

  void reload() => load(reset: true);

  Future<void> load({bool reset = false}) async {
    if (reset) {
      gen++;
      items.clear();
      offset = 0;
      hasMore = true;
      loading = false;
      error = false;
    }
    if (loading || !hasMore) return;
    final my = gen;
    final asRec = rec;
    setState(() {
      loading = true;
      error = false;
    });
    final r = await widget.cloud.rest('POST',
        asRec ? '/rest/v1/rpc/recommended_communities' : '/rest/v1/rpc/communities_page',
        body: asRec
            ? {'p_limit': 20, 'p_offset': offset}
            : {'p_q': q.isEmpty ? null : q, 'p_category': cat, 'p_joined': widget.mine, 'p_limit': 20, 'p_offset': offset});
    if (!mounted || my != gen) return;
    if (r.$1 == 200 && r.$2 is List) {
      final l = [for (final e in r.$2 as List) Comm.fromJson(Map.from(e as Map))];
      setState(() {
        items.addAll(l);
        offset += l.length;
        hasMore = l.length >= 20;
        loading = false;
      });
    } else {
      setState(() {
        loading = false;
        error = true;
      });
    }
  }

  Future<void> join(Comm cm) async {
    final r = await widget.cloud.rest('POST', '/rest/v1/rpc/join_community', body: {'p_c': cm.id});
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is String) {
      setState(() {
        cm.myStatus = r.$2 as String;
        if (cm.myStatus == 'active') {
          cm.myRole = 'member';
          cm.members++;
        }
      });
      widget.onSnack(cm.myStatus == 'active' ? 'انضممت للمجتمع' : 'تم إرسال طلب الانضمام');
    } else {
      widget.onSnack(_cErr(r.$2));
    }
  }

  Widget joinBtn(Comm cm) {
    if (cm.isMember) return Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary);
    if (cm.isPending) return const Text('بانتظار الموافقة', style: TextStyle(fontSize: 11));
    return FilledButton.tonal(
      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12), minimumSize: const Size(0, 34)),
      onPressed: () => join(cm),
      child: Text(cm.isPrivate ? 'طلب انضمام' : 'انضمام'),
    );
  }

  Widget tile(Comm cm) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: ListTile(
          onTap: () => widget.onOpen(cm.id),
          leading: _CAvatar(cm.avatar, cm.name),
          isThreeLine: (cm.description ?? '').isNotEmpty,
          title: Row(children: [
            Flexible(
                child: fw.Text(cm.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
            if (cm.isPrivate) const Padding(padding: EdgeInsetsDirectional.only(start: 4), child: Icon(Icons.lock_outline, size: 14)),
          ]),
          subtitle: fw.Text(
            '${T(kCommCats[cm.category] ?? cm.category)} • ${cm.members} ${T('عضو')}${(cm.description ?? '').isEmpty ? '' : '\n${cm.description}'}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: joinBtn(cm),
        ),
      );

  Widget retry() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_rounded, size: 40),
          const SizedBox(height: 8),
          const Text('تعذر التحميل'),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: () => load(reset: true), child: const Text('إعادة المحاولة')),
        ]),
      );

  Widget empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.groups_2_outlined, size: 48),
            const SizedBox(height: 8),
            Text(widget.mine ? 'لم تنضم لأي مجتمع بعد' : 'لا توجد مجتمعات مطابقة', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: widget.onCreate, child: const Text('إنشاء مجتمع')),
          ]),
        ),
      );

  Widget body() {
    if (items.isEmpty && loading) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty && error) return retry();
    if (items.isEmpty) return empty();
    final head = rec ? 1 : 0;
    return RefreshIndicator(
      onRefresh: () async => load(reset: true),
      child: ListView.builder(
        controller: sc,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: items.length + head + 1,
        itemBuilder: (c, i) {
          if (head == 1 && i == 0) {
            return const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 2), child: Text('مقترحة لك', style: TextStyle(fontWeight: FontWeight.w800)));
          }
          final k = i - head;
          if (k < items.length) return tile(items[k]);
          if (loading) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          if (error) {
            return TextButton(onPressed: () => load(), child: const Text('إعادة المحاولة'));
          }
          return const SizedBox(height: 8);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      if (!widget.mine) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            controller: qc,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: T('ابحث عن مجتمع أو اهتمام'),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onChanged: (v) {
              deb?.cancel();
              deb = Timer(const Duration(milliseconds: 450), () {
                q = v.trim();
                load(reset: true);
              });
            },
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              for (final e in <String?, String>{null: 'الكل', ...kCommCats}.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: cat == e.key,
                    onSelected: (_) {
                      cat = e.key;
                      load(reset: true);
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
      Expanded(child: body()),
    ]);
  }
}

// ---------------------------- create ----------------------------
class CreateCommunityPage extends StatefulWidget {
  final Cloud cloud;
  final void Function(String) onSnack;
  const CreateCommunityPage({super.key, required this.cloud, required this.onSnack});
  @override
  State<CreateCommunityPage> createState() => _CreateCommunityPageState();
}

class _CreateCommunityPageState extends State<CreateCommunityPage> {
  final nc = TextEditingController(), dc = TextEditingController(), rc = TextEditingController();
  String cat = 'sports';
  final tags = <String>{};
  bool priv = false, busy = false;
  String? img;

  @override
  void dispose() {
    nc.dispose();
    dc.dispose();
    rc.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    final name = nc.text.trim();
    if (name.length < 3 || name.length > 40) {
      widget.onSnack('اسم المجتمع من 3 إلى 40 حرفاً');
      return;
    }
    if (tags.isEmpty) {
      widget.onSnack('اختر اهتماماً واحداً على الأقل');
      return;
    }
    setState(() => busy = true);
    String? av;
    if (img != null) {
      av = await _uploadImage(widget.cloud, img!);
      if (av == null) {
        if (mounted) setState(() => busy = false);
        widget.onSnack('تعذر رفع الصورة');
        return;
      }
    }
    final r = await widget.cloud.rest('POST', '/rest/v1/rpc/create_community', body: {
      'p_name': name,
      'p_description': dc.text.trim(),
      'p_category': cat,
      'p_interests': tags.toList(),
      'p_private': priv,
      'p_avatar': av,
      'p_rules': rc.text.trim(),
    });
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is String) {
      Navigator.pop(context, r.$2 as String);
    } else {
      setState(() => busy = false);
      widget.onSnack(_cErr(r.$2));
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
        appBar: AppBar(title: const Text('إنشاء مجتمع')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: GestureDetector(
              onTap: busy
                  ? null
                  : () async {
                      final p = await _pickImagePath(512);
                      if (p != null && mounted) setState(() => img = p);
                    },
              child: Stack(alignment: Alignment.bottomRight, children: [
                CircleAvatar(
                  radius: 42,
                  backgroundColor: Theme.of(c).colorScheme.primary.withAlpha(46),
                  backgroundImage: img == null ? null : FileImage(File(img!)),
                  child: img == null ? const Icon(Icons.groups_2_outlined, size: 36) : null,
                ),
                CircleAvatar(
                    radius: 14, backgroundColor: Theme.of(c).colorScheme.primary, child: const Icon(Icons.camera_alt, size: 15, color: Colors.white)),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
              controller: nc,
              maxLength: 40,
              decoration: InputDecoration(labelText: T('اسم المجتمع'), border: const OutlineInputBorder())),
          const SizedBox(height: 8),
          TextField(
              controller: dc,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(labelText: T('الوصف'), border: const OutlineInputBorder())),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: cat,
            decoration: InputDecoration(labelText: T('الفئة'), border: const OutlineInputBorder()),
            items: [for (final e in kCommCats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => cat = v ?? cat),
          ),
          const SizedBox(height: 14),
          const Text('الاهتمامات (حتى 5)', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in kCommTags.entries)
              FilterChip(
                label: Text(e.value),
                selected: tags.contains(e.key),
                onSelected: (v) {
                  if (v && tags.length >= 5) {
                    widget.onSnack('الحد الأقصى 5 اهتمامات');
                    return;
                  }
                  setState(() => v ? tags.add(e.key) : tags.remove(e.key));
                },
              ),
          ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: priv,
            onChanged: (v) => setState(() => priv = v),
            title: const Text('مجتمع خاص'),
            subtitle: const Text('الانضمام بموافقتك، والمنشورات للأعضاء فقط'),
          ),
          TextField(
              controller: rc,
              maxLength: 600,
              maxLines: 4,
              decoration: InputDecoration(labelText: T('قواعد المجتمع (اختياري)'), border: const OutlineInputBorder())),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy ? null : submit,
            child: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('إنشاء'),
          ),
        ]),
      );
}

// ---------------------------- community details ----------------------------
class CommunityPage extends StatefulWidget {
  final Cloud cloud;
  final String meU, cid;
  final Set<String> blocked;
  final void Function(String) onSnack, onBlock;
  const CommunityPage(
      {super.key,
      required this.cloud,
      required this.meU,
      required this.cid,
      required this.blocked,
      required this.onSnack,
      required this.onBlock});
  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  Comm? cm;
  bool loadingC = true, errC = false, busyJoin = false;
  final posts = <Map<String, dynamic>>[];
  final sc = ScrollController();
  bool loadingP = false, errP = false, hasMore = true;
  int offset = 0;
  final rx = <String, Set<String>>{};
  final cmt = <String, int>{};

  @override
  void initState() {
    super.initState();
    sc.addListener(() {
      if (sc.hasClients && sc.position.pixels > sc.position.maxScrollExtent - 300) loadPosts();
    });
    loadCommunity();
  }

  @override
  void dispose() {
    sc.dispose();
    super.dispose();
  }

  Future<void> loadCommunity() async {
    setState(() {
      loadingC = true;
      errC = false;
    });
    final r = await widget.cloud.rest('POST', '/rest/v1/rpc/community_get', body: {'p_c': widget.cid});
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is List && (r.$2 as List).isNotEmpty) {
      setState(() {
        cm = Comm.fromJson(Map.from((r.$2 as List).first as Map));
        loadingC = false;
      });
      if (cm!.canView) {
        loadPosts(reset: true);
      } else {
        setState(() => posts.clear());
      }
    } else if (r.$1 == 200) {
      widget.onSnack('المجتمع غير موجود');
      Navigator.pop(context);
    } else {
      setState(() {
        loadingC = false;
        errC = true;
      });
    }
  }

  Future<void> loadPosts({bool reset = false}) async {
    if (reset) {
      posts.clear();
      offset = 0;
      hasMore = true;
      loadingP = false;
      errP = false;
    }
    if (loadingP || !hasMore || cm == null || !cm!.canView) return;
    setState(() {
      loadingP = true;
      errP = false;
    });
    final r = await widget.cloud.rest('GET',
        '/rest/v1/community_posts?community_id=eq.${widget.cid}&order=created_at.desc&limit=15&offset=$offset&select=*');
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is List) {
      final l = [for (final e in r.$2 as List) Map<String, dynamic>.from(e as Map)];
      offset += l.length;
      hasMore = l.length >= 15;
      posts.addAll(l.where((p) => !widget.blocked.contains(p['author'])));
      setState(() => loadingP = false);
      loadCounts(l);
    } else {
      setState(() {
        loadingP = false;
        errP = true;
      });
    }
  }

  Future<void> loadCounts(List<Map<String, dynamic>> l) async {
    if (l.isEmpty) return;
    final ids = l.map((p) => p['id']).join(',');
    final a = await widget.cloud.rest('GET', '/rest/v1/community_reactions?post_id=in.($ids)&select=post_id,u&limit=5000');
    final b = await widget.cloud.rest('GET', '/rest/v1/community_comments?post_id=in.($ids)&select=post_id&limit=5000');
    if (!mounted) return;
    setState(() {
      if (a.$1 == 200 && a.$2 is List) {
        for (final p in l) {
          rx[p['id'] as String] = {};
        }
        for (final e in a.$2 as List) {
          rx[e['post_id'] as String]?.add(e['u'] as String);
        }
      }
      if (b.$1 == 200 && b.$2 is List) {
        for (final p in l) {
          cmt[p['id'] as String] = 0;
        }
        for (final e in b.$2 as List) {
          final k = e['post_id'] as String;
          cmt[k] = (cmt[k] ?? 0) + 1;
        }
      }
    });
  }

  Future<void> join() async {
    setState(() => busyJoin = true);
    final r = await widget.cloud.rest('POST', '/rest/v1/rpc/join_community', body: {'p_c': widget.cid});
    if (!mounted) return;
    setState(() => busyJoin = false);
    if (r.$1 == 200) {
      widget.onSnack(r.$2 == 'active' ? 'انضممت للمجتمع' : 'تم إرسال طلب الانضمام');
      loadCommunity();
    } else {
      widget.onSnack(_cErr(r.$2));
    }
  }

  Future<void> leave() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('مغادرة المجتمع؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('مغادرة')),
        ],
      ),
    );
    if (ok != true) return;
    final r = await widget.cloud.rest('POST', '/rest/v1/rpc/leave_community', body: {'p_c': widget.cid});
    if (!mounted) return;
    if (r.$1 >= 200 && r.$1 < 300) {
      loadCommunity();
    } else {
      widget.onSnack(_cErr(r.$2));
    }
  }

  Future<void> manage() async {
    final res = await Navigator.push<String>(
        context,
        MaterialPageRoute(
            builder: (_) => ManageCommunityPage(cloud: widget.cloud, meU: widget.meU, cm: cm!, onSnack: widget.onSnack)));
    if (!mounted) return;
    if (res == 'deleted') {
      Navigator.pop(context);
    } else {
      loadCommunity();
    }
  }

  Future<void> toggle(Map<String, dynamic> p) async {
    final id = p['id'] as String;
    final set = rx.putIfAbsent(id, () => {});
    final had = set.contains(widget.meU);
    setState(() => had ? set.remove(widget.meU) : set.add(widget.meU));
    final r = had
        ? await widget.cloud.rest('DELETE', '/rest/v1/community_reactions?post_id=eq.$id&uid=eq.${widget.cloud.uid}')
        : await widget.cloud.rest('POST', '/rest/v1/community_reactions',
            headers: {'Prefer': 'return=minimal'}, body: {'post_id': id, 'community_id': widget.cid, 'u': widget.meU});
    if (r.$1 < 200 || r.$1 >= 300) {
      if (!mounted) return;
      setState(() => had ? set.add(widget.meU) : set.remove(widget.meU));
      widget.onSnack(_cErr(r.$2));
    }
  }

  Future<void> postAction(String v, Map<String, dynamic> p) async {
    final id = p['id'] as String;
    final au = p['author'] as String;
    if (v == 'del') {
      final r = await widget.cloud.rest('DELETE', '/rest/v1/community_posts?id=eq.$id');
      if (!mounted) return;
      if (r.$1 >= 200 && r.$1 < 300) {
        setState(() => posts.removeWhere((x) => x['id'] == id));
      } else {
        widget.onSnack(_cErr(r.$2));
      }
    } else if (v == 'rep') {
      await _report(context, widget.cloud, widget.meU, widget.cid, type: 'post', target: au, id: id, onSnack: widget.onSnack);
    } else if (v == 'blk') {
      widget.onBlock(au);
      if (mounted) setState(() => posts.removeWhere((x) => x['author'] == au));
    }
  }

  void openComments(Map<String, dynamic> p) {
    final id = p['id'] as String;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => _CommentsSheet(
        cloud: widget.cloud,
        meU: widget.meU,
        cid: widget.cid,
        postId: id,
        canComment: cm?.isMember ?? false,
        isMod: cm?.isMod ?? false,
        blocked: widget.blocked,
        onSnack: widget.onSnack,
        onBlock: widget.onBlock,
        onCount: (n) {
          if (mounted) setState(() => cmt[id] = n);
        },
      ),
    );
  }

  Future<void> newPost() async {
    final t = TextEditingController();
    String? img;
    var busy = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, st) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: t,
              minLines: 2,
              maxLines: 6,
              maxLength: 2000,
              decoration: InputDecoration(hintText: T('اكتب منشوراً للمجتمع...'), border: const OutlineInputBorder()),
            ),
            if (img != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Stack(alignment: Alignment.topRight, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(File(img!), height: 140, width: double.infinity, fit: BoxFit.cover)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => st(() => img = null)),
                ]),
              ),
            Row(children: [
              IconButton(
                icon: const Icon(Icons.add_photo_alternate_outlined),
                onPressed: busy
                    ? null
                    : () async {
                        final p = await _pickImagePath(1080);
                        if (p != null) st(() => img = p);
                      },
              ),
              const Spacer(),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        final body = t.text.trim();
                        if (body.isEmpty && img == null) return;
                        st(() => busy = true);
                        String? media;
                        if (img != null) {
                          media = await _uploadImage(widget.cloud, img!);
                          if (media == null) {
                            st(() => busy = false);
                            widget.onSnack('تعذر رفع الصورة');
                            return;
                          }
                        }
                        final id = '${widget.meU}${DateTime.now().microsecondsSinceEpoch}';
                        final r = await widget.cloud.rest('POST', '/rest/v1/community_posts',
                            headers: {'Prefer': 'return=minimal'},
                            body: {'id': id, 'community_id': widget.cid, 'author': widget.meU, 'body': body.isEmpty ? null : body, 'media': media});
                        if (r.$1 >= 200 && r.$1 < 300) {
                          if (c.mounted) Navigator.pop(c);
                          if (mounted) loadPosts(reset: true);
                        } else {
                          st(() => busy = false);
                          widget.onSnack(_cErr(r.$2));
                        }
                      },
                child: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('نشر'),
              ),
            ]),
          ]),
        ),
      ),
    );
    t.dispose();
  }

  Widget header(Comm c) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _CAvatar(c.avatar, c.name, r: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: fw.Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
                if (c.isPrivate) const Padding(padding: EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.lock_outline, size: 16)),
              ]),
              const SizedBox(height: 2),
              fw.Text('${T(kCommCats[c.category] ?? c.category)} • ${c.members} ${T('عضو')}', style: TextStyle(color: cs.onSurface.withAlpha(160))),
            ]),
          ),
        ]),
        if ((c.description ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: fw.Text(c.description!)),
        if (c.interests.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final t in c.interests) Chip(label: Text(kCommTags[t] ?? t), visualDensity: VisualDensity.compact),
            ]),
          ),
        if ((c.rules ?? '').isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('قواعد المجتمع', style: TextStyle(fontWeight: FontWeight.w700)),
            children: [Align(alignment: AlignmentDirectional.centerStart, child: fw.Text(c.rules!))],
          ),
        const SizedBox(height: 10),
        if (c.isMember && !c.isOwner)
          OutlinedButton(onPressed: leave, child: const Text('مغادرة المجتمع'))
        else if (c.isPending)
          const OutlinedButton(onPressed: null, child: Text('بانتظار موافقة المشرف'))
        else if (!c.isMember)
          FilledButton(onPressed: busyJoin ? null : join, child: Text(c.isPrivate ? 'طلب انضمام' : 'انضمام')),
      ]),
    );
  }

  Widget postCard(Map<String, dynamic> p) {
    final cs = Theme.of(context).colorScheme;
    final id = p['id'] as String;
    final au = p['author'] as String;
    final body = p['body'] as String?;
    final media = p['media'] as String?;
    final at = DateTime.tryParse('${p['created_at']}')?.toLocal() ?? DateTime.now();
    final liked = rx[id]?.contains(widget.meU) ?? false;
    final n = rx[id]?.length ?? 0;
    final mine = au == widget.meU;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _CAvatar(null, au, r: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                fw.Text('@$au', style: const TextStyle(fontWeight: FontWeight.w700)),
                fw.Text(T(ago(at)), style: TextStyle(fontSize: 11, color: cs.onSurface.withAlpha(150))),
              ]),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => postAction(v, p),
              itemBuilder: (_) => [
                if (mine || (cm?.isMod ?? false)) const PopupMenuItem(value: 'del', child: Text('حذف')),
                if (!mine) const PopupMenuItem(value: 'rep', child: Text('إبلاغ')),
                if (!mine) const PopupMenuItem(value: 'blk', child: Text('حظر المستخدم')),
              ],
            ),
          ]),
          if (body != null && body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6, right: 8), child: fw.Text(body)),
          if (media != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network('$sbUrl/storage/v1/object/public/orx/$media',
                    width: double.infinity, height: 240, fit: BoxFit.cover, errorBuilder: (c, e, s) => const SizedBox.shrink()),
              ),
            ),
          const SizedBox(height: 8),
          Row(children: [
            InkWell(
              onTap: (cm?.isMember ?? false) ? () => toggle(p) : null,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(children: [
                  OrxBolt(size: 24, color: liked ? cs.primary : cs.onSurfaceVariant, filled: liked),
                  const SizedBox(width: 4),
                  fw.Text('$n'),
                ]),
              ),
            ),
            const SizedBox(width: 14),
            InkWell(
              onTap: () => openComments(p),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(children: [
                  const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                  const SizedBox(width: 4),
                  fw.Text('${cmt[id] ?? 0}'),
                ]),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget bodyView() {
    final c = cm!;
    final canView = c.canView;
    final extra = !canView ? 1 : (posts.isEmpty && !loadingP ? 1 : 0);
    return RefreshIndicator(
      onRefresh: loadCommunity,
      child: ListView.builder(
        controller: sc,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 90),
        itemCount: 1 + (canView ? posts.length : 0) + 1 + extra,
        itemBuilder: (ctx, i) {
          if (i == 0) return header(c);
          final k = i - 1;
          if (canView && k < posts.length) return postCard(posts[k]);
          final r = k - (canView ? posts.length : 0);
          if (r == 0) {
            if (!canView) {
              return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(children: [
                    Icon(Icons.lock_outline, size: 40),
                    SizedBox(height: 8),
                    Text('هذا مجتمع خاص. انضم ليظهر لك محتواه.', textAlign: TextAlign.center),
                  ]));
            }
            if (loadingP) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
            if (errP) return TextButton(onPressed: () => loadPosts(), child: const Text('إعادة المحاولة'));
            if (posts.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد منشورات بعد')));
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = cm;
    return Scaffold(
      appBar: AppBar(
        title: fw.Text(c?.name ?? T('المجتمع'), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (c != null && c.isMod) IconButton(tooltip: T('إدارة المجتمع'), icon: const Icon(Icons.admin_panel_settings_outlined), onPressed: manage),
          if (c != null && !c.isOwner)
            PopupMenuButton<String>(
              onSelected: (v) => _report(context, widget.cloud, widget.meU, widget.cid,
                  type: 'community', target: c.name, id: widget.cid, onSnack: widget.onSnack),
              itemBuilder: (_) => const [PopupMenuItem(value: 'rep', child: Text('إبلاغ عن المجتمع'))],
            ),
        ],
      ),
      body: loadingC
          ? const Center(child: CircularProgressIndicator())
          : (errC || c == null)
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.cloud_off_rounded, size: 40),
                    const SizedBox(height: 8),
                    const Text('تعذر التحميل'),
                    const SizedBox(height: 8),
                    OutlinedButton(onPressed: loadCommunity, child: const Text('إعادة المحاولة')),
                  ]),
                )
              : bodyView(),
      floatingActionButton: (c != null && c.isMember)
          ? FloatingActionButton.extended(onPressed: newPost, icon: const Icon(Icons.edit_outlined), label: const Text('منشور جديد'))
          : null,
    );
  }
}

// ---------------------------- comments ----------------------------
class _CommentsSheet extends StatefulWidget {
  final Cloud cloud;
  final String meU, cid, postId;
  final bool canComment, isMod;
  final Set<String> blocked;
  final void Function(String) onSnack, onBlock;
  final void Function(int) onCount;
  const _CommentsSheet(
      {required this.cloud,
      required this.meU,
      required this.cid,
      required this.postId,
      required this.canComment,
      required this.isMod,
      required this.blocked,
      required this.onSnack,
      required this.onBlock,
      required this.onCount});
  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final list = <Map<String, dynamic>>[];
  final tc = TextEditingController();
  bool loading = true, error = false, sending = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    tc.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = false;
    });
    final r = await widget.cloud.rest('GET',
        '/rest/v1/community_comments?post_id=eq.${Uri.encodeComponent(widget.postId)}&order=created_at.asc&limit=200');
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is List) {
      list
        ..clear()
        ..addAll([for (final e in r.$2 as List) Map<String, dynamic>.from(e as Map)].where((x) => !widget.blocked.contains(x['author'])));
      widget.onCount(list.length);
      setState(() => loading = false);
    } else {
      setState(() {
        loading = false;
        error = true;
      });
    }
  }

  Future<void> send() async {
    final t = tc.text.trim();
    if (t.isEmpty || sending) return;
    setState(() => sending = true);
    final id = '${widget.meU}${DateTime.now().microsecondsSinceEpoch}';
    final r = await widget.cloud.rest('POST', '/rest/v1/community_comments',
        headers: {'Prefer': 'return=minimal'},
        body: {'id': id, 'post_id': widget.postId, 'community_id': widget.cid, 'author': widget.meU, 'body': t});
    if (!mounted) return;
    setState(() => sending = false);
    if (r.$1 >= 200 && r.$1 < 300) {
      tc.clear();
      load();
    } else {
      widget.onSnack(_cErr(r.$2));
    }
  }

  Future<void> act(String v, Map<String, dynamic> e) async {
    final id = e['id'] as String;
    final au = e['author'] as String;
    if (v == 'del') {
      final r = await widget.cloud.rest('DELETE', '/rest/v1/community_comments?id=eq.${Uri.encodeComponent(id)}');
      if (!mounted) return;
      if (r.$1 >= 200 && r.$1 < 300) {
        load();
      } else {
        widget.onSnack(_cErr(r.$2));
      }
    } else if (v == 'rep') {
      await _report(context, widget.cloud, widget.meU, widget.cid, type: 'comment', target: au, id: id, onSnack: widget.onSnack);
    } else if (v == 'blk') {
      widget.onBlock(au);
      if (mounted) {
        setState(() => list.removeWhere((x) => x['author'] == au));
        widget.onCount(list.length);
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(c).size.height * .7,
        child: Column(children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('التعليقات', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error
                    ? Center(child: OutlinedButton(onPressed: load, child: const Text('إعادة المحاولة')))
                    : list.isEmpty
                        ? const Center(child: Text('لا توجد تعليقات بعد'))
                        : ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (ctx, i) {
                              final e = list[i];
                              final au = e['author'] as String;
                              final mine = au == widget.meU;
                              return ListTile(
                                dense: true,
                                leading: _CAvatar(null, au, r: 15),
                                title: fw.Text('@$au', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                subtitle: fw.Text('${e['body']}'),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (v) => act(v, e),
                                  itemBuilder: (_) => [
                                    if (mine || widget.isMod) const PopupMenuItem(value: 'del', child: Text('حذف')),
                                    if (!mine) const PopupMenuItem(value: 'rep', child: Text('إبلاغ')),
                                    if (!mine) const PopupMenuItem(value: 'blk', child: Text('حظر المستخدم')),
                                  ],
                                ),
                              );
                            },
                          ),
          ),
          if (widget.canComment)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: tc,
                    maxLength: 300,
                    decoration: InputDecoration(hintText: T('اكتب تعليقاً...'), isDense: true, counterText: '', border: const OutlineInputBorder()),
                    onSubmitted: (_) => send(),
                  ),
                ),
                IconButton(onPressed: sending ? null : send, icon: const Icon(Icons.send_rounded)),
              ]),
            )
          else
            const Padding(padding: EdgeInsets.all(12), child: Text('انضم للمجتمع لتتمكن من التعليق')),
        ]),
      ),
    );
  }
}

// ---------------------------- management ----------------------------
class ManageCommunityPage extends StatefulWidget {
  final Cloud cloud;
  final String meU;
  final Comm cm;
  final void Function(String) onSnack;
  const ManageCommunityPage({super.key, required this.cloud, required this.meU, required this.cm, required this.onSnack});
  @override
  State<ManageCommunityPage> createState() => _ManageCommunityPageState();
}

class _ManageCommunityPageState extends State<ManageCommunityPage> {
  final req = <Map<String, dynamic>>[];
  final members = <Map<String, dynamic>>[];
  bool loading = true, error = false, saving = false;
  late final nc = TextEditingController(text: widget.cm.name);
  late final dc = TextEditingController(text: widget.cm.description ?? '');
  late final rc = TextEditingController(text: widget.cm.rules ?? '');

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    nc.dispose();
    dc.dispose();
    rc.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = false;
    });
    final r = await widget.cloud.rest('GET',
        '/rest/v1/community_members?community_id=eq.${widget.cm.id}&select=uid,u,role,status,joined_at&order=joined_at.asc&limit=500');
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is List) {
      final l = [for (final e in r.$2 as List) Map<String, dynamic>.from(e as Map)];
      setState(() {
        req
          ..clear()
          ..addAll(l.where((m) => m['status'] == 'pending'));
        members
          ..clear()
          ..addAll(l.where((m) => m['status'] == 'active'));
        loading = false;
      });
    } else {
      setState(() {
        loading = false;
        error = true;
      });
    }
  }

  Future<void> rpc(String fn, Map<String, dynamic> body, {String? ok}) async {
    final r = await widget.cloud.rest('POST', '/rest/v1/rpc/$fn', body: body);
    if (!mounted) return;
    if (r.$1 >= 200 && r.$1 < 300) {
      if (ok != null) widget.onSnack(ok);
      load();
    } else {
      widget.onSnack(_cErr(r.$2));
    }
  }

  Future<void> save() async {
    final n = nc.text.trim();
    if (n.length < 3 || n.length > 40) {
      widget.onSnack('اسم المجتمع من 3 إلى 40 حرفاً');
      return;
    }
    setState(() => saving = true);
    final r = await widget.cloud.rest('PATCH', '/rest/v1/communities?id=eq.${widget.cm.id}',
        headers: {'Prefer': 'return=minimal'},
        body: {'name': n, 'description': dc.text.trim().isEmpty ? null : dc.text.trim(), 'rules': rc.text.trim().isEmpty ? null : rc.text.trim()});
    if (!mounted) return;
    setState(() => saving = false);
    widget.onSnack(r.$1 >= 200 && r.$1 < 300 ? 'تم الحفظ' : _cErr(r.$2));
  }

  Future<void> deleteCommunity() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف المجتمع نهائياً؟'),
        content: const Text('سيتم حذف كل المنشورات والتعليقات والأعضاء ولا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    final r = await widget.cloud.rest('POST', '/rest/v1/rpc/delete_community', body: {'p_c': widget.cm.id});
    if (!mounted) return;
    if (r.$1 >= 200 && r.$1 < 300) {
      Navigator.pop(context, 'deleted');
    } else {
      widget.onSnack(_cErr(r.$2));
    }
  }

  Widget requestsTab() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error) return Center(child: OutlinedButton(onPressed: load, child: const Text('إعادة المحاولة')));
    if (req.isEmpty) return const Center(child: Text('لا توجد طلبات انضمام'));
    return ListView(children: [
      for (final m in req)
        ListTile(
          leading: _CAvatar(null, m['u'] as String, r: 18),
          title: fw.Text('@${m['u']}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
                icon: const Icon(Icons.close, color: Colors.redAccent),
                onPressed: () => rpc('review_request', {'p_c': widget.cm.id, 'p_uid': m['uid'], 'p_approve': false}, ok: 'تم الرفض')),
            IconButton(
                icon: const Icon(Icons.check, color: Colors.green),
                onPressed: () => rpc('review_request', {'p_c': widget.cm.id, 'p_uid': m['uid'], 'p_approve': true}, ok: 'تمت الموافقة')),
          ]),
        ),
    ]);
  }

  Widget membersTab() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error) return Center(child: OutlinedButton(onPressed: load, child: const Text('إعادة المحاولة')));
    final owner = widget.cm.isOwner;
    return ListView(children: [
      for (final m in members)
        ListTile(
          leading: _CAvatar(null, m['u'] as String, r: 18),
          title: fw.Text('@${m['u']}'),
          subtitle: Text(m['role'] == 'owner' ? 'المالك' : (m['role'] == 'moderator' ? 'مشرف' : 'عضو عادي')),
          trailing: m['role'] == 'owner' || m['uid'] == widget.cloud.uid
              ? null
              : PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'rm') {
                      rpc('remove_member', {'p_c': widget.cm.id, 'p_uid': m['uid']}, ok: 'تمت الإزالة');
                    } else {
                      rpc('set_member_role', {'p_c': widget.cm.id, 'p_uid': m['uid'], 'p_role': v}, ok: 'تم التحديث');
                    }
                  },
                  itemBuilder: (_) => [
                    if (owner && m['role'] != 'moderator') const PopupMenuItem(value: 'moderator', child: Text('ترقية إلى مشرف')),
                    if (owner && m['role'] == 'moderator') const PopupMenuItem(value: 'member', child: Text('إلغاء الإشراف')),
                    if (owner || m['role'] != 'moderator') const PopupMenuItem(value: 'rm', child: Text('إزالة من المجتمع')),
                  ],
                ),
        ),
    ]);
  }

  Widget settingsTab() => ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: nc, maxLength: 40, decoration: InputDecoration(labelText: T('اسم المجتمع'), border: const OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: dc, maxLength: 300, maxLines: 3, decoration: InputDecoration(labelText: T('الوصف'), border: const OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: rc, maxLength: 600, maxLines: 4, decoration: InputDecoration(labelText: T('قواعد المجتمع'), border: const OutlineInputBorder())),
        const SizedBox(height: 8),
        FilledButton(
            onPressed: saving ? null : save,
            child: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('حفظ')),
        if (widget.cm.isOwner) ...[
          const SizedBox(height: 24),
          OutlinedButton.icon(
              onPressed: deleteCommunity,
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              label: const Text('حذف المجتمع')),
        ],
      ]);

  @override
  Widget build(BuildContext c) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('إدارة المجتمع'),
            bottom: const TabBar(tabs: [Tab(child: Text('الطلبات')), Tab(child: Text('الأعضاء')), Tab(child: Text('التعديل'))]),
          ),
          body: TabBarView(children: [requestsTab(), membersTab(), settingsTab()]),
        ),
      );
}

// ---------------------------- أيقونات ORX ----------------------------
class OrxEye extends StatelessWidget {
  final double size;
  final Color? color;
  const OrxEye({super.key, this.size = 24, this.color});
  @override
  Widget build(BuildContext c) => CustomPaint(
        size: Size.square(size),
        painter: _EyePainter(color ?? Theme.of(c).colorScheme.onSurfaceVariant),
      );
}

class _EyePainter extends CustomPainter {
  final Color color;
  _EyePainter(this.color);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final path = Path()
      ..moveTo(w * .04, h * .5)
      ..quadraticBezierTo(w * .5, h * -.08, w * .96, h * .5)
      ..quadraticBezierTo(w * .5, h * 1.08, w * .04, h * .5)
      ..close();
    c.drawPath(path, stroke);
    c.drawCircle(Offset(w * .5, h * .5), w * .19, Paint()..color = color);
    c.drawCircle(Offset(w * .56, h * .43), w * .055, Paint()..color = Colors.white.withAlpha(220));
  }

  @override
  bool shouldRepaint(_EyePainter o) => o.color != color;
}

class OrxBolt extends StatelessWidget {
  final double size;
  final Color color;
  final bool filled;
  const OrxBolt({super.key, this.size = 24, required this.color, this.filled = true});
  @override
  Widget build(BuildContext c) => CustomPaint(size: Size.square(size), painter: _BoltPainter(color, filled));
}

class _BoltPainter extends CustomPainter {
  final Color color;
  final bool filled;
  _BoltPainter(this.color, this.filled);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final path = Path()
      ..moveTo(w * .60, h * .02)
      ..lineTo(w * .20, h * .56)
      ..lineTo(w * .47, h * .56)
      ..lineTo(w * .38, h * .98)
      ..lineTo(w * .82, h * .40)
      ..lineTo(w * .54, h * .40)
      ..close();
    if (filled) {
      c.drawPath(path, Paint()..color = color);
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * .05
            ..strokeJoin = StrokeJoin.round
            ..color = color);
    } else {
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * .08
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..color = color);
    }
  }

  @override
  bool shouldRepaint(_BoltPainter o) => o.color != color || o.filled != filled;
}

class _DashRingPainter extends CustomPainter {
  final Color color;
  _DashRingPainter(this.color);
  @override
  void paint(Canvas c, Size s) {
    final r = s.shortestSide / 2 - 2;
    final rect = Rect.fromCircle(center: s.center(Offset.zero), radius: r);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    const n = 18;
    for (var i = 0; i < n; i++) {
      c.drawArc(rect, 2 * pi * i / n, 2 * pi / n - 0.12, false, p);
    }
  }

  @override
  bool shouldRepaint(_DashRingPainter o) => o.color != color;
}

// ---------------------------- منشئ القصص النصية ----------------------------
class StoryComposerPage extends StatefulWidget {
  const StoryComposerPage({super.key});
  @override
  State<StoryComposerPage> createState() => _StoryComposerPageState();
}

class _StoryComposerPageState extends State<StoryComposerPage> {
  final t = TextEditingController();
  int bg = 0, font = 0;

  bool get arabicList => t.text.trim().isEmpty || RegExp(r'[\u0600-\u06FF]').hasMatch(t.text);
  List<int> get fonts => [
        for (var i = 0; i < kStoryFonts.length; i++)
          if (kStoryFonts[i].ar == arabicList) i,
      ];

  @override
  void dispose() {
    t.dispose();
    super.dispose();
  }

  void onText() {
    final l = fonts;
    if (!l.contains(font)) font = l.first;
    setState(() {});
  }

  @override
  Widget build(BuildContext c) {
    final l = fonts;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Container(
        decoration: BoxDecoration(
            gradient: LinearGradient(colors: kStoryBgs[bg], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(c)),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black87),
                  onPressed: () {
                    final txt = t.text.trim();
                    if (txt.isEmpty) return;
                    Navigator.pop(c, (txt, bg, font));
                  },
                  child: const Text('نشر'),
                ),
              ]),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: TextField(
                    controller: t,
                    autofocus: true,
                    maxLength: 200,
                    maxLines: null,
                    textAlign: TextAlign.center,
                    style: storyTextStyle(font),
                    cursorColor: Colors.white,
                    onChanged: (_) => onText(),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      counterText: '',
                      hintText: T('اكتب شيئاً...'),
                      hintStyle: storyTextStyle(font).copyWith(color: Colors.white54),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  for (var i = 0; i < l.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                      child: ChoiceChip(
                        showCheckmark: false,
                        selected: font == l[i],
                        onSelected: (_) => setState(() => font = l[i]),
                        label: fw.Text(arabicList ? 'أبجد ${kStoryFonts[l[i]].label}' : 'Aa ${kStoryFonts[l[i]].label}',
                            style: storyTextStyle(l[i], size: 15).copyWith(
                                color: font == l[i] ? Colors.black87 : Colors.white)),
                        backgroundColor: Colors.black26,
                        selectedColor: Colors.white,
                        side: BorderSide.none,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  for (var i = 0; i < kStoryBgs.length; i++)
                    GestureDetector(
                      onTap: () => setState(() => bg = i),
                      child: Container(
                        width: 38,
                        height: 38,
                        margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: kStoryBgs[i], begin: Alignment.topLeft, end: Alignment.bottomRight),
                          border: Border.all(color: Colors.white, width: bg == i ? 3 : 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------- ORX AI ----------------------------
class AiMsg {
  final String role, text;
  final bool error;
  AiMsg(this.role, this.text, {this.error = false});
}

bool _aiRtl(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

class AiChatPage extends StatefulWidget {
  final Cloud cloud;
  const AiChatPage({super.key, required this.cloud});
  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  final msgs = <AiMsg>[];
  final tc = TextEditingController();
  final sc = ScrollController();
  String? chatId;
  bool sending = false, loading = true;
  String? lastUser;

  static const _sugg = [
    (Icons.edit_note_rounded, 'اكتب منشوراً', 'اكتب لي منشوراً عن: '),
    (Icons.auto_fix_high_rounded, 'حسّن رسالتي', 'حسّن هذه الرسالة وصحّحها: '),
    (Icons.summarize_outlined, 'لخّص نصاً', 'لخّص لي هذا النص: '),
    (Icons.lightbulb_outline_rounded, 'اقترح أفكاراً', 'اقترح لي 5 أفكار لمحتوى أو مجتمعات عن: '),
  ];

  @override
  void initState() {
    super.initState();
    loadLatest();
  }

  @override
  void dispose() {
    tc.dispose();
    sc.dispose();
    super.dispose();
  }

  void snack(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (sc.hasClients) {
          sc.animateTo(sc.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  Future<void> loadLatest() async {
    final r = await widget.cloud.rest('GET', '/rest/v1/ai_chats?select=id&order=updated_at.desc&limit=1');
    if (r.$1 == 200 && r.$2 is List && (r.$2 as List).isNotEmpty) {
      await openChat(((r.$2 as List).first as Map)['id'] as String);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> openChat(String id) async {
    final r = await widget.cloud.rest('GET', '/rest/v1/ai_messages?chat_id=eq.$id&select=role,content&order=id.asc&limit=200');
    if (!mounted) return;
    if (r.$1 == 200 && r.$2 is List) {
      setState(() {
        chatId = id;
        msgs
          ..clear()
          ..addAll([for (final e in r.$2 as List) AiMsg((e as Map)['role'] as String, e['content'] as String)]);
      });
      toBottom();
    } else {
      snack('تعذر تحميل المحادثة');
    }
  }

  void newChat() {
    setState(() {
      chatId = null;
      lastUser = null;
      msgs.clear();
      tc.clear();
    });
  }

  Future<(int, dynamic)> _post(Map<String, Object?> body) async {
    final c = widget.cloud;
    try {
      if (!await c.ensure()) return (-1, null);
      final r = await c.hc.openUrl('POST', Uri.parse('$sbUrl/functions/v1/$kAiFn')).timeout(const Duration(seconds: 15));
      r.headers.set('apikey', sbKey);
      r.headers.set('Authorization', 'Bearer ${c.at}');
      r.headers.set('Content-Type', 'application/json');
      r.add(utf8.encode(jsonEncode(body)));
      final res = await r.close().timeout(const Duration(seconds: 60));
      final txt = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 60));
      dynamic js;
      try {
        js = txt.isEmpty ? null : jsonDecode(txt);
      } catch (_) {
        js = txt;
      }
      return (res.statusCode, js);
    } on TimeoutException {
      return (-2, null);
    } catch (_) {
      return (-1, null);
    }
  }

  String _errText(int code, dynamic b) {
    final e = b is Map ? '${b['error']}' : '';
    if (code == -1) return 'لا يوجد اتصال بالإنترنت. تأكد من الشبكة وحاول مرة أخرى.';
    if (code == -2 || code == 504) return 'انتهت مهلة الطلب. حاول مرة أخرى.';
    if (e == 'daily_limit') return 'وصلت للحد اليومي لاستخدام ORX AI. جرّب غداً.';
    if (e == 'rate_limited' || code == 429) return 'طلبات كثيرة في وقت قصير. انتظر قليلاً وحاول مرة أخرى.';
    if (e == 'not_configured') return 'ORX AI غير مُفعّل بعد من جهة الخادم.';
    if (e == 'too_long') return 'الرسالة طويلة جداً. اختصرها وحاول مرة أخرى.';
    if (e == 'chat_not_found') return 'المحادثة غير موجودة. ابدأ محادثة جديدة.';
    if (code == 401) return 'انتهت جلستك. أعد تسجيل الدخول.';
    if (code == 404) return 'خدمة ORX AI غير منشورة على الخادم بعد.';
    if (e == 'busy') return 'المساعد مشغول الآن. حاول بعد لحظات.';
    return 'تعذر الحصول على رد الآن. حاول مرة أخرى.';
  }

  Future<void> ask(String text, {bool addUser = true}) async {
    if (sending) return;
    setState(() {
      if (addUser) msgs.add(AiMsg('user', text));
      sending = true;
      lastUser = text;
    });
    toBottom();
    final r = await _post({'message': text, if (chatId != null) 'chat_id': chatId});
    if (!mounted) return;
    setState(() {
      sending = false;
      final b = r.$2;
      if (r.$1 == 200 && b is Map && b['reply'] is String) {
        chatId = (b['chat_id'] as String?) ?? chatId;
        msgs.add(AiMsg('assistant', b['reply'] as String));
      } else {
        msgs.add(AiMsg('assistant', _errText(r.$1, b), error: true));
      }
    });
    toBottom();
  }

  void send() {
    final t = tc.text.trim();
    if (t.isEmpty || sending) return;
    tc.clear();
    ask(t);
  }

  void retry() {
    final t = lastUser;
    if (t == null || sending) return;
    if (msgs.isNotEmpty && msgs.last.error) setState(() => msgs.removeLast());
    ask(t, addUser: false);
  }

  Future<void> history() async {
    final r = await widget.cloud.rest('GET', '/rest/v1/ai_chats?select=id,title,updated_at&order=updated_at.desc&limit=30');
    if (!mounted) return;
    if (r.$1 != 200 || r.$2 is! List) {
      snack('تعذر تحميل المحادثات السابقة');
      return;
    }
    final l = [for (final e in r.$2 as List) Map<String, dynamic>.from(e as Map)];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, st) => SizedBox(
          height: MediaQuery.of(c).size.height * .6,
          child: Column(children: [
            const Text('المحادثات السابقة', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Expanded(
              child: l.isEmpty
                  ? const Center(child: Text('لا توجد محادثات سابقة'))
                  : ListView(children: [
                      for (final e in l)
                        ListTile(
                          leading: const Icon(Icons.chat_bubble_outline_rounded),
                          title: fw.Text('${e['title']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () {
                            Navigator.pop(c);
                            openChat(e['id'] as String);
                          },
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final d = await widget.cloud.rest('DELETE', '/rest/v1/ai_chats?id=eq.${e['id']}');
                              if (d.$1 >= 200 && d.$1 < 300) {
                                st(() => l.remove(e));
                                if (chatId == e['id'] && mounted) {
                                  setState(() {
                                    chatId = null;
                                    msgs.clear();
                                  });
                                }
                              }
                            },
                          ),
                        ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget aiBadge({double size = 32}) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [kBubbleA, kBubbleB])),
        child: Icon(Icons.auto_awesome, size: size * .55, color: Colors.white),
      );

  Widget welcome() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            aiBadge(size: 72),
            const SizedBox(height: 14),
            const Text('مرحباً، أنا ORX AI', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('أكتب معك، أحسّن رسائلك، ألخّص، وأقترح أفكاراً. اسألني أي شيء.', textAlign: TextAlign.center),
            const SizedBox(height: 18),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (final s in _sugg)
                ActionChip(
                  avatar: Icon(s.$1, size: 18),
                  label: Text(s.$2),
                  onPressed: () {
                    tc.text = T(s.$3);
                    tc.selection = TextSelection.collapsed(offset: tc.text.length);
                    setState(() {});
                  },
                ),
            ]),
          ]),
        ),
      );

  Widget bubble(AiMsg m) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mine = m.role == 'user';
    final fg = mine ? Colors.white : (m.error ? cs.onErrorContainer : cs.onSurface);
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .85),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          decoration: BoxDecoration(
            color: mine ? null : (m.error ? cs.errorContainer : (dark ? kNavyCard : cs.surfaceContainerHigh)),
            gradient: mine ? const LinearGradient(colors: [kBubbleA, kBubbleB]) : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Directionality(
              textDirection: _aiRtl(m.text) ? TextDirection.rtl : TextDirection.ltr,
              child: SelectableText(m.text, style: TextStyle(color: fg, fontSize: 15.5, height: 1.45)),
            ),
            if (!mine)
              m.error
                  ? TextButton.icon(
                      onPressed: sending ? null : retry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('إعادة المحاولة'),
                    )
                  : IconButton(
                      tooltip: T('نسخ'),
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.copy_rounded, size: 18, color: cs.onSurfaceVariant),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: m.text));
                        if (mounted) snack('تم النسخ');
                      },
                    ),
          ]),
        ),
      ),
    );
  }

  Widget typing() {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: dark ? kNavyCard : cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(18)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 10),
          Text('ORX AI يكتب...', style: TextStyle(color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }

  Widget composer() {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final txt = tc.text;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: dark ? kNavyCard : cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(24)),
              child: TextField(
                controller: tc,
                minLines: 1,
                maxLines: 5,
                maxLength: 4000,
                textDirection: txt.trim().isEmpty ? null : (_aiRtl(txt) ? TextDirection.rtl : TextDirection.ltr),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    hintText: T('اكتب رسالتك لـ ORX AI...'), border: InputBorder.none, counterText: ''),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: sending || txt.trim().isEmpty ? null : send,
            style: IconButton.styleFrom(minimumSize: const Size(48, 48), backgroundColor: dark ? kBubbleA : null),
            icon: const Icon(Icons.send_rounded),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final dark = Theme.of(c).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? kNavyBg : null,
      appBar: AppBar(
        backgroundColor: dark ? kNavyBg : null,
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          aiBadge(),
          const SizedBox(width: 10),
          const Text('ORX AI', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [
          IconButton(tooltip: T('المحادثات السابقة'), icon: const Icon(Icons.history_rounded), onPressed: sending ? null : history),
          IconButton(tooltip: T('محادثة جديدة'), icon: const Icon(Icons.add_comment_outlined), onPressed: sending ? null : newChat),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : msgs.isEmpty && !sending
                  ? welcome()
                  : ListView.builder(
                      controller: sc,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: msgs.length + (sending ? 1 : 0),
                      itemBuilder: (ctx, i) => i < msgs.length ? bubble(msgs[i]) : typing(),
                    ),
        ),
        composer(),
      ]),
    );
  }
}

// ---------------------------- شاشة الترحيب (أول مرة) ----------------------------
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});
  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final pc = PageController();
  int page = 0;

  static const _slides = [
    (Icons.forum_rounded, 'تواصل في أي وقت', 'رسائل مشفّرة مع أصدقائك بالإنترنت، وبالبلوتوث لما يكونوا قريبين منك.'),
    (Icons.groups_2_rounded, 'مجتمعات واكتشاف', 'انضم لمجتمعات تهمّك، وشارك قصصك ومنشوراتك، وأعد نشر الأفضل بـ Relay.'),
    (Icons.auto_awesome, 'ORX AI', 'مساعدك الذكي يكتب معك، يحسّن رسائلك، ويلخّص النصوص.'),
    (Icons.lock_rounded, 'خصوصيتك أولاً', 'محادثاتك مشفّرة، وإنت اللي بتتحكم في حسابك وظهورك.'),
  ];

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  void next() {
    if (page >= _slides.length - 1) {
      Navigator.pop(context);
    } else {
      pc.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext c) {
    final last = page == _slides.length - 1;
    return Scaffold(
      backgroundColor: kNavyBg,
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(last ? '' : 'تخطّي', style: const TextStyle(color: Colors.white70)),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: pc,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => page = i),
              itemBuilder: (ctx, i) {
                final s = _slides[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: [kBubbleA, kBubbleB], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        boxShadow: [BoxShadow(color: kBubbleB.withAlpha(110), blurRadius: 30)],
                      ),
                      child: Icon(s.$1, size: 58, color: Colors.white),
                    ),
                    const SizedBox(height: 36),
                    Text(s.$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 14),
                    Text(s.$3, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.6, color: Colors.white70)),
                  ]),
                );
              },
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: page == i ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(color: page == i ? kBubbleA : Colors.white24, borderRadius: BorderRadius.circular(4)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kBubbleA, foregroundColor: Colors.white, minimumSize: const Size(0, 52)),
                onPressed: next,
                child: Text(last ? 'ابدأ الآن' : 'التالي', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
