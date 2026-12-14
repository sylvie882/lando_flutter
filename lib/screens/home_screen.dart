// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../data/api_client.dart';
import '../models/product.dart';
import 'customer_pages.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.loadRemoteData = true});
  final bool loadRemoteData;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  int? _selectedCategoryId;
  late Future<List<Product>> _featured;
  late Future<List<Product>> _topDeals;
  late Future<List<Product>> _newArrivals;
  late Future<List<Product>> _homeProducts;
  late Future<List<Map<String, dynamic>>> _categories;
  late Future<List<Map<String, dynamic>>> _banners;
  late Future<List<Map<String, dynamic>>> _interactiveBanners;
  late Future<List<Map<String, dynamic>>> _promotions;
  late Future<String?> _storeLogo;
  final _search = TextEditingController();
  final PageController _bannerController = PageController();
  Timer? _bannerTimer;
  int _bannerIndex = 0;
  String _homeActiveTab = 'fruits';

  @override
  void initState() {
    super.initState();
    _featured = widget.loadRemoteData ? _loadFeatured() : Future.value(<Product>[]);
    _topDeals = widget.loadRemoteData ? _loadTopDeals() : Future.value(<Product>[]);
    _newArrivals = widget.loadRemoteData ? _loadNewArrivals() : Future.value(<Product>[]);
    _homeProducts = widget.loadRemoteData ? _loadHomeProducts() : Future.value(<Product>[]);
    _categories = widget.loadRemoteData ? _loadCategories() : Future.value(<Map<String, dynamic>>[]);
    _banners = widget.loadRemoteData ? _loadBanners() : Future.value(<Map<String, dynamic>>[]);
    _interactiveBanners = widget.loadRemoteData ? _loadInteractiveBanners() : Future.value(<Map<String, dynamic>>[]);
    _promotions = widget.loadRemoteData ? _loadPublicPromotions() : Future.value(<Map<String, dynamic>>[]);
    _storeLogo = widget.loadRemoteData ? _loadStoreLogo() : Future.value(null);
    _startBannerRotation();
  }

  @override
  void dispose() {
    _search.dispose();
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  Future<String?> _loadStoreLogo() async {
    final response = await ApiClient.instance.get('/store/branding');
    final root = response is Map ? response : const <dynamic, dynamic>{};
    final data = root['data'] is Map ? root['data'] as Map : root;
    final logo = data['logo_url'] ?? data['logo'] ?? data['store_logo_url'];
    return ApiClient.instance.imageUrl(logo);
  }

  Future<List<Map<String, dynamic>>> _loadPublicPromotions() async {
    final data = await ApiClient.instance.get('/promotions');
    final rows = data is List ? data : (data is Map ? data['data'] : null);
    if (rows is! List) return [];
    return rows.whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .where((row) => row['is_active'] == true && row['is_public'] == true)
        .toList();
  }

  Future<List<Product>> _loadFeatured() async {
    final data = await ApiClient.instance.get('/products/featured');
    final rows = data is List ? data : (data is Map ? data['data'] : null);
    if (rows is! List) return [];
    return rows.whereType<Map>().map((e) => Product.fromJson(Map<String, dynamic>.from(e))).toList();
  }


  Future<List<Product>> _loadTopDeals() async {
    final first = await ApiClient.instance.get('/products/discounted', query: {'per_page': 100});
    List<dynamic> rows = first is Map && first['data'] is List ? List<dynamic>.from(first['data']) : [];
    final lastPage = first is Map
        ? int.tryParse((first['last_page'] ?? first['meta']?['last_page'] ?? 1).toString()) ?? 1
        : 1;
    if (lastPage > 1) {
      final pages = await Future.wait(List.generate(
        lastPage - 1,
        (index) => ApiClient.instance.get('/products/discounted', query: {'per_page': 100, 'page': index + 2}),
      ));
      for (final page in pages) {
        if (page is Map && page['data'] is List) rows.addAll(page['data'] as List);
      }
    }
    final products = rows.whereType<Map>()
        .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final unique = <int, Product>{};
    for (final product in products) {
      unique[product.id] = product;
    }
    final sorted = unique.values.toList();
    sorted.sort((a, b) {
      final discountA = a.price > 0 ? (a.price - a.displayPrice) / a.price : 0.0;
      final discountB = b.price > 0 ? (b.price - b.displayPrice) / b.price : 0.0;
      return discountB.compareTo(discountA);
    });
    return sorted;
  }

  Future<List<Product>> _loadNewArrivals() async {
    final data = await ApiClient.instance.get('/products', query: {
      'per_page': 12,
      'sort': 'created_at',
      'order': 'desc',
    });
    final rows = data is Map ? data['data'] : null;
    if (rows is! List) return [];
    return rows.whereType<Map>()
        .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }


  Future<List<Product>> _loadHomeProducts() async {
    if (_homeActiveTab == 'offers') {
      final responses = await Future.wait([
        ApiClient.instance.get('/products', query: {'per_page': 100, 'category_id': 45}),
        ApiClient.instance.get('/products', query: {'per_page': 100, 'category_id': 46}),
      ]);
      final products = <Product>[];
      for (final response in responses) {
        final rows = _extractRows(response, ['data', 'products', 'items']);
        products.addAll(rows.whereType<Map>().map((e) => Product.fromJson(Map<String, dynamic>.from(e))));
      }
      return products.where((p) => p.discountedPrice != null && p.discountedPrice! > 0 && p.discountedPrice! < p.price).toList();
    }
    final categoryId = _homeActiveTab == 'vegetables' ? 46 : 45;
    final data = await ApiClient.instance.get('/products', query: {'per_page': 100, 'category_id': categoryId});
    final rows = _extractRows(data, ['data', 'products', 'items']);
    return rows.whereType<Map>().map((e) => Product.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  List<dynamic> _extractRows(dynamic payload, List<String> keys) {
    var value = payload;
    for (var depth = 0; depth < 4; depth++) {
      if (value is List) return value;
      if (value is! Map) return const [];
      dynamic next;
      for (final key in keys) {
        if (value[key] != null) { next = value[key]; break; }
      }
      if (next == null) return const [];
      value = next;
    }
    return value is List ? value : const [];
  }

  String? _firstImage(Map<String, dynamic> item, List<String> keys) {
    for (final key in keys) {
      final value = item[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is Map) {
        final nested = value['url'] ?? value['image_url'] ?? value['path'];
        if (nested is String && nested.trim().isNotEmpty) return nested.trim();
      }
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _loadCategories() async {
    final data = await ApiClient.instance.get('/categories/tree');
    final rows = _extractRows(data, ['data', 'categories', 'items']);
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e))
        .where((e) => e['is_active'] != false && e['is_active'] != 0)
        .toList()
      ..sort((a, b) => (int.tryParse(a['order']?.toString() ?? '0') ?? 0)
          .compareTo(int.tryParse(b['order']?.toString() ?? '0') ?? 0));
  }

  Future<List<Map<String, dynamic>>> _loadBanners() async {
    final data = await ApiClient.instance.get('/banners/homepage');
    final rows = _extractRows(data, ['data', 'banners', 'items']);
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e))
        .where((e) => e['is_active'] == true || e['is_active'] == 1 ||
            e['is_active']?.toString().toLowerCase() == 'true' ||
            e['is_active'] == null)
        .where((e) => _firstImage(e, ['mobile_image_url', 'image_url', 'image',
            'mobile_image', 'banner_image', 'image_path']) != null)
        .toList()
      ..sort((a, b) => (int.tryParse(a['order']?.toString() ?? '0') ?? 0)
          .compareTo(int.tryParse(b['order']?.toString() ?? '0') ?? 0));
  }

  Future<List<Map<String, dynamic>>> _loadInteractiveBanners() async {
    dynamic response;
    try {
      response = await ApiClient.instance.get('/banners/interactive', query: {'limit': 60});
    } catch (_) {
      response = await ApiClient.instance.get('/banners', query: {'type': 'interactive', 'limit': 60});
    }
    var rows = _extractRows(response, ['data', 'banners', 'items', 'results']);
    // Match the website's public feed fallback if the dedicated feed returns no records.
    if (rows.isEmpty) {
      try {
        final fallback = await ApiClient.instance.get('/banners', query: {'type': 'interactive', 'limit': 60});
        rows = _extractRows(fallback, ['data', 'banners', 'items', 'results']);
      } catch (_) {}
    }
    return rows.whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .where((row) {
          final active = row['is_active'];
          final isActive = active == null || active == true || active == 1 ||
              active.toString().toLowerCase() == 'true' || active.toString() == '1';
          final type = (row['type'] ?? 'interactive').toString().toLowerCase();
          final image = _firstImage(row, [
            'desktop_image_url', 'image_url', 'image', 'desktop_image',
            'mobile_image_url', 'mobile_image', 'banner_image', 'image_path',
          ]);
          return isActive && (type == 'interactive' || type.isEmpty) && image != null;
        })
        .toList()
      ..sort((a, b) => (int.tryParse(a['order']?.toString() ?? '0') ?? 0)
          .compareTo(int.tryParse(b['order']?.toString() ?? '0') ?? 0));
  }

  void _openInteractiveBanner(Map<String, dynamic> banner) {
    final id = int.tryParse(banner['id']?.toString() ?? '');
    if (id != null) {
      ApiClient.instance.post('/banners/$id/track-click').catchError((_) => null);
    }
    final link = (banner['button_link'] ?? banner['link'] ?? '').toString();
    final path = Uri.tryParse(link)?.path ?? link;
    final productId = RegExp(r'/products/(\d+)').firstMatch(path)?.group(1);
    if (productId != null) {
      final parsedId = int.tryParse(productId);
      if (parsedId != null) Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailPage(productId: parsedId)));
      return;
    }
    if (path.startsWith('/deals') || path.startsWith('/promotions')) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const PromotionsPage()));
      return;
    }
    if (path.startsWith('/cart')) { setState(() => _tab = 2); return; }
    if (path.startsWith('/wishlist')) { setState(() => _tab = 3); return; }
    final linkedCategory = RegExp(r'/categories/([^/?#]+)').firstMatch(path)?.group(1);
    final slug = (banner['category_slug'] ?? linkedCategory ?? '').toString();
    _categories.then((categories) {
      Map<String, dynamic>? match;
      if (slug.isNotEmpty) {
        for (final category in categories) {
          if ((category['slug'] ?? '').toString() == slug) { match = category; break; }
        }
      }
      if (!mounted) return;
      setState(() {
        _selectedCategoryId = int.tryParse(match?['id']?.toString() ?? '');
        _tab = 1;
      });
    });
  }

  Widget _interactiveBannerRail() => FutureBuilder<List<Map<String, dynamic>>>(
    future: _interactiveBanners,
    builder: (context, snapshot) {
      final banners = snapshot.data ?? const <Map<String, dynamic>>[];
      if (banners.isEmpty) return const SizedBox.shrink();
      return LayoutBuilder(builder: (context, constraints) {
        final cardWidth = ((constraints.maxWidth - 32 - 16) / 3).clamp(88.0, 180.0).toDouble();
        return SizedBox(
        height: 130,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
          scrollDirection: Axis.horizontal,
          itemCount: banners.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final banner = banners[index];
            final bannerImage = ApiClient.instance.imageUrl(_firstImage(banner, ['desktop_image_url', 'image_url', 'image', 'desktop_image', 'mobile_image_url', 'mobile_image']));
            return SizedBox(
              width: cardWidth,
              child: Material(
                color: const Color(0xFFF7F7F5),
                borderRadius: BorderRadius.circular(13),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openInteractiveBanner(banner),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (bannerImage != null)
                        CachedNetworkImage(
                          imageUrl: bannerImage,
                          fit: BoxFit.contain,
                          placeholder: (_, _) => const ColoredBox(color: Color(0xFFF7F7F5)),
                          errorWidget: (_, _, _) => const ColoredBox(color: Color(0xFFEAF2FB)),
                        ),

                    ],
                  ),
                ),
              ),
            );
          },
        ),
        );
      });
    },
  );

  void _startBannerRotation() {
    _bannerTimer = Timer.periodic(const Duration(seconds: 6), (_) async {
      final banners = await _banners;
      if (!mounted || banners.length < 2 || !_bannerController.hasClients) return;
      final next = (_bannerIndex + 1) % banners.length;
      _bannerController.animateToPage(
        next,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOut,
      );
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _featured = _loadFeatured();
      _topDeals = _loadTopDeals();
      _newArrivals = _loadNewArrivals();
      _homeProducts = _loadHomeProducts();
      _categories = _loadCategories();
      _banners = _loadBanners();
      _interactiveBanners = _loadInteractiveBanners();
    });
    await Future.wait([_featured, _topDeals, _newArrivals, _homeProducts, _categories, _banners, _interactiveBanners]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            _homeContent(),
            _catalogContent(),
            BasketPage(loadRemoteData: widget.loadRemoteData),
            WishlistPage(loadRemoteData: widget.loadRemoteData),
            AccountPage(loadRemoteData: widget.loadRemoteData),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (value) => setState(() => _tab = value),
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE3F3E9),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'Shop'),
          NavigationDestination(icon: Icon(Icons.shopping_bag_outlined), selectedIcon: Icon(Icons.shopping_bag), label: 'Basket'),
          NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Saved'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
        ],
      ),
    );
  }

  Widget _homeContent() {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _header()),
          SliverToBoxAdapter(child: _searchBar()),
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 1), child: _hero())),
          SliverToBoxAdapter(child: _interactiveBannerRail()),
          SliverToBoxAdapter(child: _sectionTitle('Shop by department', 'All categories', () => setState(() => _tab = 1))),
          SliverToBoxAdapter(child: _categoryRail()),
          SliverToBoxAdapter(child: _topDealsSection()),
          SliverToBoxAdapter(child: _sectionTitle('Popular in store', 'View all', () => setState(() => _tab = 1))),
          SliverToBoxAdapter(child: _featuredGrid()),
          SliverToBoxAdapter(child: _sectionTitle('New arrivals', 'View all', () => setState(() => _tab = 1))),
          SliverToBoxAdapter(child: _newArrivalsGrid()),
          SliverToBoxAdapter(child: _sectionTitle('Shop your Favourites', 'Shop all', () => setState(() => _tab = 1))),
          SliverToBoxAdapter(child: _homeProductsGrid()),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 6, 18, 4),
    child: Row(children: [
      FutureBuilder<String?>(
        future: _storeLogo,
        builder: (context, snapshot) {
          final logo = snapshot.data;
          if (logo == null || logo.isEmpty) return const SizedBox(width: 132, height: 44);
          return SizedBox(
            width: 132,
            height: 44,
            child: CachedNetworkImage(
              imageUrl: logo,
              fit: BoxFit.contain,
              alignment: Alignment.centerLeft,
              placeholder: (_, _) => const SizedBox.shrink(),
              errorWidget: (_, _, _) => const SizedBox.shrink(),
            ),
          );
        },
      ),
      const Spacer(),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        TextButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SupportPage())),
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 20), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          child: const Text('Support', style: TextStyle(fontSize: 10, color: Color(0xFF344054), fontWeight: FontWeight.w600)),
        ),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _promotions,
          builder: (context, snapshot) {
            final rows = snapshot.data ?? const <Map<String, dynamic>>[];
            if (rows.isEmpty) return const SizedBox.shrink();
            final promo = rows.first;
            final code = (promo['code'] ?? '').toString();
            final name = (promo['name'] ?? 'Special offer').toString();
            final value = promo['discount_value']?.toString() ?? '';
            final suffix = promo['type'] == 'percentage' ? '%' : '';
            return Text('$name · $code · $value$suffix OFF',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10, color: Color(0xFF004E9A), fontWeight: FontWeight.w900));
          },
        ),
      ]),
      const SizedBox(width: 8),
      IconButton(onPressed: () => setState(() => _tab = 2), icon: const Icon(Icons.shopping_bag_outlined)),
    ]),
  );

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 2),
    child: TextField(
      controller: _search,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search groceries, home, beauty and more',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
      onSubmitted: (value) => setState(() => _tab = 1),
    ),
  );


  Widget _hero() => FutureBuilder<List<Map<String, dynamic>>>(
    future: _banners,
    builder: (context, snapshot) {
      final banners = snapshot.data ?? [];
      if (banners.isEmpty) {
        return Container(
          width: double.infinity,
          height: 140,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF003B6F), Color(0xFF004E9A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Center(
            child: Text(
              'Good choices. Great prices.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900),
            ),
          ),
        );
      }
      return LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        final heroHeight = (width * 0.38).clamp(125.0, 160.0).toDouble();
        return Column(children: [
          SizedBox(
            width: double.infinity,
            height: heroHeight,
            child: PageView.builder(
              controller: _bannerController,
              itemCount: banners.length,
              onPageChanged: (index) => setState(() => _bannerIndex = index),
              itemBuilder: (context, index) {
                final banner = banners[index];
                final image = ApiClient.instance.imageUrl(_firstImage(banner, [
                  'mobile_image_url', 'image_url', 'image', 'mobile_image',
                  'banner_image', 'image_path',
                ]));
                if (image == null) return const SizedBox.shrink();
                return GestureDetector(
                  onTap: () => _openInteractiveBanner(banner),
                  child: SizedBox.expand(
                    child: CachedNetworkImage(
                      imageUrl: image,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      alignment: Alignment.center,
                      placeholder: (_, _) => Container(color: const Color(0xFFF0F3F0)),
                      errorWidget: (_, _, _) => Container(
                        color: const Color(0xFFF0F3F0),
                        child: const Center(child: Icon(Icons.image_not_supported_outlined, size: 38)),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ]);
      });
    },
  );

  Widget _sectionTitle(String title, String action, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
    child: Row(children: [
      Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF1C2921)))),
      TextButton(onPressed: onTap, child: Text(action, style: const TextStyle(color: Color(0xFF004E9A), fontWeight: FontWeight.w700))),
    ]),
  );

  Widget _categoryRail() => SizedBox(
    height: 174,
    child: FutureBuilder<List<Map<String, dynamic>>>(
      future: _categories,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final categories = snapshot.data ?? [];
        if (categories.isEmpty) return const Center(child: Text('Categories will appear here', style: TextStyle(color: Colors.black54)));
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          scrollDirection: Axis.horizontal,
          itemCount: categories.length > 12 ? 12 : categories.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final category = categories[index];
            final name = (category['name'] ?? 'Shop').toString();
            final image = ApiClient.instance.imageUrl(_firstImage(category, [
              'image_url', 'image', 'thumbnail_url', 'thumbnail', 'icon_url',
              'image_path', 'photo_url',
            ]));
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() { _selectedCategoryId = int.tryParse(category['id']?.toString() ?? ''); _tab = 1; }),
              child: Container(
                width: 112,
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(8)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: SizedBox(
                      width: 112,
                      height: 112,
                      child: image == null
                        ? Container(color: const Color(0xFFF0F3F0), child: const Icon(Icons.shopping_bag_outlined, color: Color(0xFF004E9A), size: 32))
                        : CachedNetworkImage(
                            imageUrl: image,
                            fit: BoxFit.contain,
                            placeholder: (_, _) => Container(color: const Color(0xFFF0F3F0)),
                            errorWidget: (_, _, _) => Container(color: const Color(0xFFF0F3F0), child: const Icon(Icons.image_not_supported_outlined, color: Colors.black26)),
                          ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Text(name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                ]),
              ),
            );
          },
        );
      },
    ),
  );

  Widget _featuredGrid() => FutureBuilder<List<Product>>(
    future: _featured,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
      if (snapshot.hasError) return _errorPanel('Could not load products. Pull down to retry.');
      final products = snapshot.data ?? [];
      if (products.isEmpty) return const Padding(padding: EdgeInsets.all(22), child: Center(child: Text('New products are coming soon.')));
      return LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - 36 - 16) / 3;
        return SizedBox(
          height: 250,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => SizedBox(width: width, child: _productCard(products[index])),
          ),
        );
      });
    },
  );

  Widget _topDealsSection() => FutureBuilder<List<Product>>(
    future: _topDeals,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()));
      }
      final products = snapshot.data ?? [];
      if (products.isEmpty) return const SizedBox.shrink();
      return Column(children: [
        _sectionTitle('Top deals', 'View all', () => setState(() => _tab = 1)),
        LayoutBuilder(builder: (context, constraints) {
          final width = ((constraints.maxWidth - 36 - 16) / 3).clamp(96.0, 190.0).toDouble();
          return SizedBox(
            height: 250,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) => SizedBox(
                width: width,
                child: _productCard(products[index]),
              ),
            ),
          );
        }),
      ]);
    },
  );

  Widget _newArrivalsGrid() => FutureBuilder<List<Product>>(
    future: _newArrivals,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError || (snapshot.data ?? []).isEmpty) return const SizedBox.shrink();
      final products = snapshot.data!;
      return LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - 36 - 16) / 3;
        return SizedBox(
          height: 250,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => SizedBox(width: width, child: _productCard(products[index])),
          ),
        );
      });
    },
  );

  Widget _productCard(Product product) => Container(
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFEAEAEA))),
    clipBehavior: Clip.antiAlias,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AspectRatio(
        aspectRatio: 1,
        child: Stack(children: [
          Positioned.fill(
            child: product.imageUrl == null
              ? Container(color: const Color(0xFFF0F3F0), child: const Icon(Icons.image_outlined, size: 34, color: Colors.black26))
              : CachedNetworkImage(imageUrl: product.imageUrl!, fit: BoxFit.contain, placeholder: (_, _) => Container(color: const Color(0xFFF0F3F0)), errorWidget: (_, _, _) => const Icon(Icons.image_not_supported_outlined, color: Colors.black26)),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(7, 7, 7, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Text('KSh ${product.displayPrice.toStringAsFixed(0)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF004E9A))),
          if (product.discountedPrice != null) Text('KSh ${product.price.toStringAsFixed(0)}', style: const TextStyle(fontSize: 9, decoration: TextDecoration.lineThrough, color: Colors.black45)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(7, 0, 7, 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          SizedBox(
            width: 26,
            height: 26,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 26, height: 26),
              padding: EdgeInsets.zero,
              tooltip: 'View product',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailPage(productId: product.id))),
              icon: const Icon(Icons.remove_red_eye_outlined, size: 14, color: Color(0xFF263238)),
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 26,
            height: 26,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 26, height: 26),
              padding: EdgeInsets.zero,
              tooltip: 'Add to cart',
              onPressed: !product.inStock ? null : () async {
                try {
                  final quantity = await ApiClient.instance.addProductToCart(
                    productId: product.id,
                    unitPrice: product.displayPrice,
                    stockQuantity: product.stockQuantity,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(quantity > 1
                        ? '$quantity × ${product.name} added to meet the KSh 100 minimum.'
                        : '${product.name} added to basket'),
                    ));
                  }
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.instance.errorMessage(e))));
                }
              },
              icon: const Icon(Icons.add_shopping_cart, size: 14, color: Color(0xFF166534)),
            ),
          ),
        ]),
      ),
    ]),
  );


  Widget _homeProductsGrid() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text('🍎 Fruits'), selected: _homeActiveTab == 'fruits', onSelected: (_) => _setHomeTab('fruits')),
          ChoiceChip(label: const Text('🥦 Vegetables'), selected: _homeActiveTab == 'vegetables', onSelected: (_) => _setHomeTab('vegetables')),
          ChoiceChip(label: const Text('🏷️ Offers'), selected: _homeActiveTab == 'offers', onSelected: (_) => _setHomeTab('offers')),
        ]),
      ),
      FutureBuilder<List<Product>>(
        future: _homeProducts,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
          }
          if (snapshot.hasError || (snapshot.data ?? []).isEmpty) {
            return const Padding(padding: EdgeInsets.symmetric(horizontal: 18, vertical: 12), child: Text('No products available in this selection yet.', style: TextStyle(color: Colors.black54)));
          }
          final products = snapshot.data!;
          return LayoutBuilder(builder: (context, constraints) {
            final width = (constraints.maxWidth - 36 - 16) / 3;
            return SizedBox(
              height: 250,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: products.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) => SizedBox(width: width, child: _productCard(products[index])),
              ),
            );
          });
        },
      ),
    ],
  );

  void _setHomeTab(String tab) {
    if (_homeActiveTab == tab) return;
    setState(() {
      _homeActiveTab = tab;
      _homeProducts = _loadHomeProducts();
    });
  }

  Widget _catalogContent() => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 12), child: Row(children: [
      const Expanded(child: Text('Shop all', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900))),
      IconButton(onPressed: () => setState(() => _tab = 0), icon: const Icon(Icons.home_outlined)),
    ])),
    SizedBox(height: 58, child: FutureBuilder<List<Map<String,dynamic>>>(
      future: _categories,
      builder: (context,snapshot) {
        final rows=snapshot.data ?? [];
        return ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChoiceChip(label: const Text('All'), selected: _selectedCategoryId == null, onSelected: (_) => setState(() => _selectedCategoryId = null))),
            ...rows.map((category) {
              final id=int.tryParse(category['id']?.toString() ?? '');
              return Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: ChoiceChip(label: Text((category['name'] ?? 'Category').toString()), selected: id != null && id == _selectedCategoryId, onSelected: (_) => setState(() => _selectedCategoryId = id)));
            }),
          ],
        );
      },
    )),
    Expanded(child: FutureBuilder<List<Product>>(
      future: widget.loadRemoteData ? _loadAllProducts() : Future.value(<Product>[]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return _errorPanel('Unable to load the catalogue.');
        final products = snapshot.data ?? [];
        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: GridView.builder(
            padding: const EdgeInsets.all(14),
            physics: const AlwaysScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: .52, crossAxisSpacing: 10, mainAxisSpacing: 12),
            itemCount: products.length,
            itemBuilder: (_, i) => _productCard(products[i]),
          ),
        );
      },
    )),
  ]);

  Future<List<Product>> _loadAllProducts() async {
    final data = await ApiClient.instance.get('/products', query: {'per_page': 40, if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(), if (_selectedCategoryId != null) 'category_id': _selectedCategoryId});
    final rows = data is Map ? data['data'] : null;
    if (rows is! List) return [];
    return rows.whereType<Map>().map((e) => Product.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Widget _errorPanel(String message) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.cloud_off_outlined, size: 34, color: Colors.black38),
      const SizedBox(height: 8),
      Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
      TextButton(onPressed: _refresh, child: const Text('Try again')),
    ])),
  );
}
