import 'package:auto_route/auto_route.dart';

import 'main.dart';

part 'router.gr.dart';

@AutoRouterConfig()
class AppRouter extends RootStackRouter {
  @override
  List<AutoRoute> get routes => [
        AutoRoute(page: LadderRoute.page, path: '/', initial: true),
        AutoRoute(page: PinRoute.page, path: '/pin'),
        AutoRoute(
          page: TabsFadeRoute.page,
          path: '/fade',
          children: [
            AutoRoute(page: FadeARoute.page, path: 'a', initial: true),
            AutoRoute(page: FadeBRoute.page, path: 'b'),
          ],
        ),
        AutoRoute(
          page: TabsDirectRoute.page,
          path: '/direct',
          children: [
            AutoRoute(page: DirectARoute.page, path: 'a', initial: true),
            AutoRoute(page: DirectBRoute.page, path: 'b'),
          ],
        ),
      ];
}
