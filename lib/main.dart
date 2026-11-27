import 'dart:async';
import 'dart:js_interop'; // JSArray.toDart 扩展

import 'package:web/web.dart' as web; // 探针写 document.title/浮层，HTML 层不受 Flutter 丢内容影响；skwasm 无 dart:html 用 package:web

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';

import 'router.dart';

void main() => runApp(const ReproApp());

final _router = AppRouter();

class ReproApp extends StatefulWidget {
  const ReproApp({super.key});

  @override
  State<ReproApp> createState() => _ReproAppState();
}

class _ReproAppState extends State<ReproApp> with SingleTickerProviderStateMixin {
  // 永久微动的外层透明度：静止态丢内容、动画期正常——复现「动画期」状态不撒手
  late final AnimationController _ticker = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.99, end: 0.996).animate(_ticker),
      child: MaterialApp.router(
        title: 'iOS26 Repro',
        routerConfig: _router.config(),
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      ),
    );
  }
}

/// 阶梯页 v4：外层永久微动 Fade（App 级）+ 探针双通道（标题/document.title）+ 层包裹对照行
@RoutePage()
class LadderPage extends StatelessWidget {
  const LadderPage({super.key});

  // const 构造约束下探针只能挂静态；双页同栈时同值可接受
  static final _probe = ValueNotifier<String>('probe…');
  static String? _firstAnim;
  static DateTime? _t0;
  static int _rsz = 0;
  static Size? _lastMq;
  static final _lines = <String>[];
  static BuildContext? _ctx;
  static VoidCallback? _readFn;
  static Timer? _timer;

  // 浮层日志：DOM 层死态也在，8 行滚动保留时间线（y/pad 突变、wasm/coi 全在）
  static void _log(String line) {
    _lines.add(line);
    if (_lines.length > 8) _lines.removeAt(0);
    web.document.getElementById('probe-ov')?.textContent = _lines.join('\n');
  }

  // 对照组 1 槽位：postFrame 读真实布局 → 标题(关键字段前置,栏只容~24字) + 浮层全文
  Widget _ctlBox() {
    return LayoutBuilder(builder: (ctx, _) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        void read() {
          final ro = ctx.findRenderObject();
          if (ro is! RenderBox || !ro.hasSize) return;
          final a = ModalRoute.of(ctx)?.animation;
          const names = {
            AnimationStatus.dismissed: 'idle',
            AnimationStatus.forward: 'fwd',
            AnimationStatus.reverse: 'rev',
            AnimationStatus.completed: 'done',
          };
          final st = names[a?.status] ?? '?';
          _firstAnim ??= '$st${a != null ? a.value.toStringAsFixed(2) : ''}';
          final mq = MediaQuery.of(ctx); // 全量：padding/viewInsets 异常靠它抓
          if (_lastMq != null && _lastMq != mq.size) _rsz++;
          _lastMq = mq.size;
          _t0 ??= DateTime.now();
          final t = DateTime.now().difference(_t0!).inMilliseconds;
          final p = ro.localToGlobal(Offset.zero);
          final entries = web.window.performance.getEntriesByType('resource').toDart;
          final wasmLoaded = entries.any((e) => e.name.contains('main.dart.wasm'));
          final coi = web.window.crossOriginIsolated;
          final y = p.dy.toStringAsFixed(0);
          final pt = mq.padding.top.toStringAsFixed(0);
          final r1 = '${ro.size.width.toStringAsFixed(0)}x${ro.size.height.toStringAsFixed(0)}';
          final now = '$st${a != null ? a.value.toStringAsFixed(2) : ''}';
          web.document.title =
              'R w=${wasmLoaded ? 1 : 0} c=${coi ? 1 : 0} y=$y p=$pt';
          final s = 'r1=$r1@$y mq=${mq.size.width.toStringAsFixed(0)}x${mq.size.height.toStringAsFixed(0)}'
              ' rsz=$_rsz t=${t}ms coi=$coi wasm=$wasmLoaded'
              ' padT=$pt padB=${mq.padding.bottom.toStringAsFixed(0)}'
              ' insT=${mq.viewInsets.top.toStringAsFixed(0)}'
              ' first=$_firstAnim now=$now';
          _probe.value = s;
          _log('${t}ms y=$y p=$pt r1=$r1 rsz=$_rsz w=${wasmLoaded ? 1 : 0}'
              ' c=${coi ? 1 : 0} mq=${mq.size.width.toStringAsFixed(0)}x${mq.size.height.toStringAsFixed(0)} now=$now');
        }

        _ctx = ctx;
        _readFn = read;
        _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
          // Flutter 帧停了定时器照跑：死态时间线全靠它
          final c = _ctx;
          if (c != null && c.mounted) _readFn?.call();
        });
        read();
        // 闪后无布局也不会再触发读取：1.5s 补一发拿静止态
        Future.delayed(const Duration(milliseconds: 1500), read);
      });
      return _box(Colors.blue);
    });
  }

  // 滚动子树样本：v14 证明静止态整根消失，这里做被救对象
  Widget _miniLv() {
    return SizedBox(
      height: 44,
      child: ListView(
        padding: EdgeInsets.zero,
        children: const [
          ColoredBox(
              color: Colors.cyan,
              child: SizedBox(
                  height: 14,
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(' lv row1',
                          style: TextStyle(fontSize: 10, color: Colors.black))))),
          ColoredBox(
              color: Colors.amber,
              child: SizedBox(
                  height: 14,
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(' lv row2',
                          style: TextStyle(fontSize: 10, color: Colors.black))))),
          ColoredBox(
              color: Colors.lime,
              child: SizedBox(
                  height: 14,
                  child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(' lv row3',
                          style: TextStyle(fontSize: 10, color: Colors.black))))),
        ],
      ),
    );
  }

  Widget _row(String label, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            child: Text(label,
                style: const TextStyle(
                    color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _box(Color c) => ColoredBox(color: c, child: const SizedBox(height: 20));

  // 死后能否重画的分水岭：500ms 改字强制子树重光栅——死后还在跳=重画可救
  static Widget _blink() => const _BlinkText();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ladder v3', style: TextStyle(fontSize: 16)),
            ValueListenableBuilder<String>(
              valueListenable: _probe,
              builder: (_, s, _) =>
                  Text(s, style: const TextStyle(fontSize: 9, color: Colors.black87)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => context.router.push(const TabsFadeRoute()),
            child: const Text('Fade→'),
          ),
          TextButton(
            onPressed: () => context.router.push(const TabsDirectRoute()),
            child: const Text('Direct→'),
          ),
          TextButton(
            onPressed: () => context.router.push(const PinRoute()),
            child: const Text('Pin→'),
          ),
        ],
      ),
      body: ColoredBox(
        color: Colors.red,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _row('ctl box', _ctlBox()),
              _row('ctl text',
                  const Text('plain text', style: TextStyle(color: Colors.white, fontSize: 14))),
              _row('F1 box(alpha255层)',
                  FadeTransition(
                      opacity: kAlwaysCompleteAnimation, child: _box(Colors.purple))),
              _row('OP99 box', Opacity(opacity: 0.99, child: _box(Colors.orange))),
              _row('OP99 text',
                  Opacity(
                      opacity: 0.99,
                      child: const Text('op99 text', style: TextStyle(color: Colors.white, fontSize: 14)))),
              _row('OP99 LV', Opacity(opacity: 0.99, child: _miniLv())),
              _row('OP99 Card',
                  Opacity(
                      opacity: 0.99,
                      child: const Card(child: ListTile(dense: true, title: Text('card', style: TextStyle(fontSize: 12)))))),
              _row('RB box', RepaintBoundary(child: _box(Colors.green))),
              _row('RB LV', RepaintBoundary(child: _miniLv())),
              _row('bare LV', _miniLv()),
              _row('blink500ms', _blink()),
              const SizedBox(height: 6),
              const Text(
                  'v4判读: 外层永久微动Fade生效则全活=修复方向; 探针看微信标题栏「R …」: r1尺寸异常=布局问题, 正常=绘制问题',
                  style: TextStyle(color: Colors.white, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 复刻 home 结构: 红底 + AutoTabsRouter 默认(FadeTransition)
@RoutePage()
class TabsFadePage extends StatelessWidget {
  const TabsFadePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AutoTabsRouter(
      routes: const [FadeARoute(), FadeBRoute()],
      builder: (context, child) {
        final tabsRouter = AutoTabsRouter.of(context);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Fade(默认) 复刻home'),
            actions: [
              TextButton(onPressed: () => context.router.maybePop(), child: const Text('←')),
            ],
          ),
          body: ColoredBox(color: Colors.red, child: child),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: tabsRouter.activeIndex,
            onTap: tabsRouter.setActiveIndex,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home), label: 'A'),
              BottomNavigationBarItem(icon: Icon(Icons.person), label: 'B'),
            ],
          ),
        );
      },
    );
  }
}

/// 替代方案: transitionBuilder 直通, 无 FadeTransition/OpacityLayer
@RoutePage()
class TabsDirectPage extends StatelessWidget {
  const TabsDirectPage({super.key});

  @override
  Widget build(BuildContext context) {
    return AutoTabsRouter(
      routes: const [DirectARoute(), DirectBRoute()],
      transitionBuilder: (context, child, animation) => child,
      builder: (context, child) {
        final tabsRouter = AutoTabsRouter.of(context);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Direct 直通无Fade'),
            actions: [
              TextButton(onPressed: () => context.router.maybePop(), child: const Text('←')),
            ],
          ),
          body: ColoredBox(color: Colors.red, child: child),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: tabsRouter.activeIndex,
            onTap: tabsRouter.setActiveIndex,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home), label: 'A'),
              BottomNavigationBarItem(icon: Icon(Icons.person), label: 'B'),
            ],
          ),
        );
      },
    );
  }
}

Color _c(int i) => Colors.primaries[i % Colors.primaries.length];

@RoutePage()
class FadeAPage extends StatelessWidget {
  const FadeAPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _c(0),
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: const [
              Text('FadeA 内容: Card+Text', style: TextStyle(fontSize: 16)),
              Icon(Icons.directions_boat, size: 40),
            ]),
          ),
        ),
      ),
    );
  }
}

@RoutePage()
class FadeBPage extends StatelessWidget {
  const FadeBPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _c(3),
      child: const Center(child: Text('FadeB 纯文字', style: TextStyle(fontSize: 18))),
    );
  }
}

@RoutePage()
class DirectAPage extends StatelessWidget {
  const DirectAPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _c(0),
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: const [
              Text('DirectA 内容: Card+Text', style: TextStyle(fontSize: 16)),
              Icon(Icons.directions_boat, size: 40),
            ]),
          ),
        ),
      ),
    );
  }
}

@RoutePage()
class DirectBPage extends StatelessWidget {
  const DirectBPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _c(3),
      child: const Center(child: Text('DirectB 纯文字', style: TextStyle(fontSize: 18))),
    );
  }
}

class _BlinkText extends StatefulWidget {
  const _BlinkText();
  @override
  State<_BlinkText> createState() => _BlinkTextState();
}

class _BlinkTextState extends State<_BlinkText> {
  bool _on = true;
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(
        const Duration(milliseconds: 500), (_) => setState(() => _on = !_on));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(_on ? 'blink ON' : 'blink OFF',
        style: TextStyle(
            color: _on ? Colors.white : Colors.yellow,
            fontSize: 14,
            fontWeight: FontWeight.bold));
  }
}

/// 修法候选：钉死 padding/viewInsets/viewPadding——测「微信乱报 inset 触发丢内容」假说
@RoutePage()
class PinPage extends StatelessWidget {
  const PinPage({super.key});
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        padding: EdgeInsets.zero,
        viewPadding: EdgeInsets.zero,
        viewInsets: EdgeInsets.zero,
      ),
      child: const LadderPage(),
    );
  }
}
