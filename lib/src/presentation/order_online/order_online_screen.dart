import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:customer_core/customer_core.dart';
import 'package:customer_core/gen/assets.gen.dart';
import 'package:customer_core/src/application/table/table_provider.dart';
import 'package:customer_core/src/presentation/reservation/table_reservation_screen.dart';
import 'package:flutter/services.dart';
import 'package:customer_core/src/application/home/home_provider.dart';
import 'package:customer_core/src/application/products/products_provider.dart';
import 'package:customer_core/src/presentation/order_online/categories/categories_screen.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:customer_core/src/application/order/order_provider.dart';
import 'package:customer_core/src/presentation/order_online/home/order_online_home_screen.dart';
import 'package:customer_core/src/presentation/order_online/orders/order_history_screens.dart';
import 'package:customer_core/src/presentation/order_online/profile/profile_screen.dart';
import 'package:provider/provider.dart';
import 'package:customer_core/src/presentation/widgets/custom_nav_item.dart';

import '../../application/cart/cart_provider.dart';
import '../../core/theme/app_colors.dart';

enum _TabId { home, categories, reservations, orders, profile }

class _NavTab {
  final _TabId id;
  final String label;
  final LottieGenImage icon;
  final Widget page;

  const _NavTab(this.id, this.label, this.icon, this.page);
}

@RoutePage()
class OrderOnlineScreen extends StatefulWidget {
  const OrderOnlineScreen({super.key});

  @override
  State<OrderOnlineScreen> createState() => _OrderOnlineScreenState();
}

class _OrderOnlineScreenState extends State<OrderOnlineScreen> {
  final ValueNotifier<int> currentPageNotifier = ValueNotifier(0);

  List<_NavTab> _buildTabs(bool reservationEnabled) => [
    _NavTab(
      _TabId.home,
      "Home",
      Assets.lib.assets.lottie.homeIconLottieGrey,
      const OrderOnlineHomeScreen(key: ValueKey('home')),
    ),
    _NavTab(
      _TabId.categories,
      "Categories",
      Assets.lib.assets.lottie.categoryIconLottieGrey,
      const CategoriesScreen(key: ValueKey('categories')),
    ),
    if (reservationEnabled)
      _NavTab(
        _TabId.reservations,
        "Reservations",
        Assets.lib.assets.lottie.calendar,
        TableReservationScreen(key: const ValueKey('reservations')),
      ),
    _NavTab(
      _TabId.orders,
      "Orders",
      Assets.lib.assets.lottie.historyIconLottieGrey,
      const OrderHistoryScreen(false, key: ValueKey('orders')),
    ),
    _NavTab(
      _TabId.profile,
      "Profile",
      Assets.lib.assets.lottie.profileIconLottieGrey,
      ProfileScreen(false, () {}, key: const ValueKey('profile')),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OrderProvider>().fetchAllOrders();
      context.read<TableProvider>().fetchReservationSettings();
    });
  }

  bool newNavBar = true;
  bool showConfirmDelete = false;

  // @override
  // void initState() {
  //   WidgetsBinding.instance.addPostFrameCallback((_) {
  //     context.read<OrderProvider>().fetchAllOrders();
  //   });
  //   super.initState();
  // }

  @override
  Widget build(BuildContext context) {
    final homeListener = context.watch<HomeProvider>();
    final tableListener = context.watch<TableProvider>();
    // final reservationEnabled = context.select<TableProvider, bool>(
    //   (p) => p.isReservationEnabled,
    // );
    final tabs = _buildTabs(tableListener.isReservationEnabled);

    return ValueListenableBuilder(
      valueListenable: homeListener.currentPage,
      builder: (context, currentPage, _) {
        final safeIndex = currentPage.clamp(0, tabs.length - 1);

        return buildBody(
          Scaffold(
            body: IndexedStack(
              index: safeIndex,
              children: tabs.map((t) => t.page).toList(),
            ),
            floatingActionButtonLocation:
                FloatingActionButtonLocation.centerDocked,
            floatingActionButton: buildFABWidget(safeIndex),
            bottomNavigationBar: buildBottomNavBar(safeIndex, tabs),
          ),
        );
      },
    );
  }

  Widget buildBottomNavBar(int currentPage, List<_NavTab> tabs) {
    final productListener = context.watch<ProductsProvider>();
    final productProvider = context.read<ProductsProvider>();
    final bottomInset = MediaQuery.of(context).viewPadding.bottom;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset : 0),
      child: Consumer<HomeProvider>(
        builder: (_, provider, __) {
          return AnimatedContainer(
            color: Colors.transparent,
            duration: const Duration(milliseconds: 300),
            height: provider.isVisible ? null : 0,
            child: Container(
              padding: const EdgeInsets.only(bottom: 25),
              child: Row(
                children: List.generate(tabs.length, (i) {
                  final tab = tabs[i];
                  return CustomNavItem(
                    selected: currentPage == i,
                    icon: tab.icon,
                    label: tab.label,
                    activeTextColor: isDark
                        ? Colors.grey
                        : theme.colorScheme.primary,
                    activeColor: theme.colorScheme.primary,
                    inactiveColor: Colors.grey,
                    onTap: () async {
                      provider.onChangeCurrentPage(i);
                      if (tab.id == _TabId.categories) {
                        await _loadCategoryProducts(
                          productListener,
                          productProvider,
                        );
                      }
                    },
                  );
                }),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _loadCategoryProducts(
    ProductsProvider listener,
    ProductsProvider provider,
  ) async {
    if (listener.categories.isEmpty) return;

    final category = listener.selectedCategory ?? listener.categories.first;
    final index =
        listener.selectedCategoryIndex ?? listener.categories.indexOf(category);

    if (category.cID != null) {
      provider.onChangeHasMoreProducts(true);
      provider.onChangeSelectedSubCategory(null);
      provider.onChangeSelectedCategoryIndex(index);

      await provider.getAllProductsByPagination(
        categoryID: category.cID!,
        isRandom: false,
        isRefresh: true,
      );
    }
  }

  Widget? buildFABWidget(int currentPage) {
    final cartListener = context.watch<CartProvider>();
    final homeListener = context.watch<HomeProvider>();

    return ValueListenableBuilder(
      valueListenable: cartListener.isCartEmptyNotifier,
      builder: (context, isVisible, child) {
        return !isVisible && (currentPage == 0 || currentPage == 1)
            ? Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  // This is the hidden confirmation container
                  if (showConfirmDelete)
                    Positioned(
                      bottom: homeListener.isVisible ? 80 : 0,
                      left: 10,
                      right: 10,
                      child: buildDeleteConfirmUI(context),
                    ),

                  // This is your original container that slides left
                  AnimatedSlide(
                    duration: const Duration(milliseconds: 250),
                    offset: showConfirmDelete
                        ? const Offset(-0.35, 0)
                        : Offset.zero,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      margin: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ).copyWith(bottom: homeListener.isVisible ? 80 : 0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppColors.kCardBackground2
                            : Theme.of(context).colorScheme.primary
                                  .withOpacity(0.1),
                        boxShadow: [
                          BoxShadow(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? AppColors.kCardBackground2
                                : Colors.white,
                            blurRadius: 0,
                            offset: const Offset(0, 0),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "TOTAL",
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: AppColors.kGray,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                Text(
                                  cartListener.totalCartItems > 0
                                      ? '${AppConfig.instance.country.symbol} ${cartListener.cartTotalPrice!.toStringAsFixed(AppConfig.instance.country.decimalPlaces)} | ${cartListener.totalCartItems} item(s)'
                                      : '${AppConfig.instance.country.symbol} 0.00',
                                  style: Theme.of(context).textTheme.bodyLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color:
                                            Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? Colors.white
                                            : null,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primary,
                              foregroundColor: AppColors.kWhite,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              context.router.push(const CartScreenRoute());
                              await context
                                  .read<CartProvider>()
                                  .listCartItems();
                            },
                            child: Text(
                              "View Cart",
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                showConfirmDelete = !showConfirmDelete;
                              });
                            },
                            icon: Icon(
                              showConfirmDelete
                                  ? Icons.close
                                  : FluentIcons.delete_24_regular,
                              color: showConfirmDelete
                                  ? Colors.grey
                                  : Colors.red,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: showConfirmDelete
                                  ? Colors.grey.withOpacity(0.2)
                                  : Colors.red.withOpacity(0.1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // if (cartListener.isProductAdded)
                  //   Positioned(
                  //     bottom: 0,
                  //     left: 0,
                  //     right: 0,
                  //     child: IgnorePointer(
                  //       child: Assets.lottie.poppersLottie.lottie(
                  //         repeat: false,
                  //       ),
                  //     ),
                  //   ),
                ],
              )
            : const SizedBox.shrink();
      },
    );
  }

  Widget buildDeleteConfirmUI(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.black
            : Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: Theme.of(context).brightness == Brightness.dark
            ? []
            : [BoxShadow(color: Colors.grey.withOpacity(0.5), blurRadius: 8)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.withOpacity(0.1),
              foregroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              await context.read<CartProvider>().clearCart();
              await context.read<CartProvider>().listCartItems();
              setState(() => showConfirmDelete = false);
            },
            child: const Text("Clear Cart"),
          ),
        ],
      ),
    );
  }

  Widget buildBody(Widget child) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light, // Android
              statusBarBrightness: Brightness.dark, // iOS
            )
          : const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark, // Android
              statusBarBrightness: Brightness.light, // iOS
            ),
      child: Platform.isIOS ? child : child,
    );
  }
}
