import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sideris/cubits/notification/notification_cubit.dart';
import 'package:sideris/cubits/settings/settings_cubit.dart';
import 'package:sideris/l10n/l10n.dart';
import 'package:sideris/pages/create_update_notification_page.dart';
import 'package:sideris/pages/home_page.dart';
import 'package:sideris/pages/settings_page.dart';
import 'package:sideris/services/notification_service.dart';
import 'package:sideris/themes/app_theme.dart';

class MainPage extends StatefulWidget {
  final NotificationService notificationService;
  const MainPage({super.key, required this.notificationService});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const List<Widget> _pages = [
    HomePage(key: ValueKey("home")),
    SettingsPage(key: ValueKey("settings")),
  ];
  int _selectedIndex = 0;

  late final AnimationController _tabAnimController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabAnimController = AnimationController(
      vsync: this,
      duration: 250.ms,
      value: 1.0,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _tabAnimController,
      curve: Curves.easeOut,
    );
    loadData();
  }

  @override
  void dispose() {
    _tabAnimController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      loadData();
    }
  }

  void _onTabOpened(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
    });
    _tabAnimController.forward(from: 0.0);
  }

  Future<void> loadData() async {
    await context.read<NotificationCubit>().loadNotifications();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: false,
      body: context.appTheme.buildBackground(
        FadeTransition(
          opacity: _fadeAnimation,
          child: IndexedStack(index: _selectedIndex, children: _pages),
        ),
      ),

      floatingActionButton: (_selectedIndex == 0)
          ? FloatingActionButton(
                  onPressed: () async {
                    await ensureNotificationPermission(context);
                    if (!context.mounted) return;
                    await Navigator.of(context).push(
                      PageRouteBuilder(
                        transitionDuration: 350.ms,
                        reverseTransitionDuration: 250.ms,
                        opaque: true,
                        barrierDismissible: false,
                        transitionsBuilder:
                            (context, animation, secondaryAnimation, child) {
                              return FadeTransition(
                                opacity: CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.fastOutSlowIn,
                                  reverseCurve: Curves.easeInCubic,
                                ),
                                child: SlideTransition(
                                  position:
                                      Tween(
                                        begin: const Offset(0, 0.2),
                                        end: Offset.zero,
                                      ).animate(
                                        CurvedAnimation(
                                          parent: animation,
                                          curve: Curves.easeOut,
                                          reverseCurve: Curves.easeIn,
                                        ),
                                      ),
                                  child: child,
                                ),
                              );
                            },
                        pageBuilder: (_, animation, secondaryAnimation) {
                          return context.appTheme.buildBackground(
                            MultiBlocProvider(
                              providers: [
                                BlocProvider.value(
                                  value: context.read<NotificationCubit>(),
                                ),
                                BlocProvider.value(
                                  value: context.read<SettingsCubit>(),
                                ),
                              ],
                              child: const CreateUpdateNotificationPage(),
                            ),
                          );
                        },
                      ),
                    );
                  },

                  child: const Icon(Icons.add),
                )
                .animate()
                .fade(duration: 400.ms)
                .slideY(duration: 400.ms, begin: 0.05, curve: Curves.easeOut)
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: Theme(
        data: context.appTheme.data.copyWith(
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
        ),
        child: BottomNavigationBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          currentIndex: _selectedIndex,
          onTap: _onTabOpened,
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.home_outlined),
              label: context.l10n.navHome,
            ),

            BottomNavigationBarItem(
              icon: const Icon(Icons.settings_outlined),
              label: context.l10n.navSettings,
            ),
          ],
        ),
      ),
    );
  }
}
