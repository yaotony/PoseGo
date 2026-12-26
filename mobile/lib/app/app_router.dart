import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../core/camera/camera_service.dart';
import '../features/capture/camera_permission_screen.dart';
import '../features/capture/capture_consent_screen.dart';
import '../features/capture/capture_onboarding_screen.dart';
import '../features/capture/capture_review_screen.dart';
import '../features/capture/capture_session_screen.dart';
import '../features/favorites/favorites_screen.dart';
import '../features/gallery/gallery_screen.dart';
import '../features/guide/composition_guide_screen.dart';
import '../features/home/home_screen.dart';
import '../features/me/about_screen.dart';
import '../features/me/account_screen.dart';
import '../features/me/me_screen.dart';
import '../features/me/sign_in_screen.dart';
import '../features/me/membership_placeholder_screen.dart';
import '../features/me/my_photos_screen.dart';
import '../features/me/settings_screen.dart';
import '../features/pose_detail/pose_detail_screen.dart';
import '../features/shell/app_shell.dart';
import 'routes.dart';

/// 建立 App 路由。
///
/// 首頁、圖鑑、收藏、我的四個分頁放在 [StatefulShellRoute] 裡，各自保留狀態；
/// 姿勢詳情與拍攝流程是全螢幕畫面，蓋在分頁列上方，由根 navigator 顯示。
GoRouter createAppRouter({String initialLocation = Routes.home}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.gallery,
                builder: (context, state) => const GalleryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.favorites,
                builder: (context, state) => const FavoritesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.me,
                builder: (context, state) => const MeScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.poseDetailPattern,
        builder: (context, state) =>
            PoseDetailScreen(poseId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.compositionGuide,
        builder: (context, state) => const CompositionGuideScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.signIn,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.account,
        builder: (context, state) => const AccountScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.membership,
        builder: (context, state) => const MembershipPlaceholderScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.myPhotos,
        builder: (context, state) => const MyPhotosScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.about,
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.captureOnboarding,
        builder: (context, state) => CaptureOnboardingScreen(
          poseId: state.uri.queryParameters[Routes.poseQuery],
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.capturePermission,
        builder: (context, state) => CameraPermissionScreen(
          initiallyBlocked: state.uri.queryParameters['state'] == 'blocked',
          poseId: state.uri.queryParameters[Routes.poseQuery],
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.captureConsent,
        builder: (context, state) => CaptureConsentScreen(
          poseId: state.uri.queryParameters[Routes.poseQuery],
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.captureSession,
        builder: (context, state) => CaptureSessionScreen(
          poseId: state.uri.queryParameters[Routes.poseQuery],
        ),
      ),
      GoRoute(
        parentNavigatorKey: rootKey,
        path: Routes.captureReview,
        // 照片由拍攝畫面以 extra 帶入；沒有（例如重建路由）時顯示空狀態。
        builder: (context, state) => CaptureReviewScreen(
          photos: state.extra is List<CapturedPhoto>
              ? state.extra! as List<CapturedPhoto>
              : const [],
        ),
      ),
    ],
  );
}
