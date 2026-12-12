// ignore_for_file: deprecated_member_use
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
  late Future<List<Map<String, dynamic>>> _categories;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _featured = widget.loadRemoteData ? _loadFeatured() : Future.value(<Product>[]);
    _categories = widget.loadRemoteData ? _loadCategories() : Future.value(<Map<String, dynamic>>[]);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Product>> _loadFeatured() async {
    final data = await ApiClient.instance.get('/products/featured');
    final rows = data is List ? data : (data is Map ? data['data'] : null);
    if (rows is! List) return [];
    return rows.whereType<Map>().map((e) => Product.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<Map<String, dynamic>>> _loadCategories() async {
    final data = await ApiClient.instance.get('/categories/tree');
    final rows = data is List ? data : (data is Map ? (data['data'] ?? data['categories']) : null);
    if (rows is! List) return [];
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> _refresh() async {
    setState(() {
      _featured = _loadFeatured();
      _categories = _loadCategories();
    });
    await Future.wait([_featured, _categories]);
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
          SliverToBoxAdapter(child: _deliveryStrip()),
          SliverToBoxAdapter(child: _hero()),
          SliverToBoxAdapter(child: _sectionTitle('Shop by category', 'See all', () => setState(() => _tab = 1))),
          SliverToBoxAdapter(child: _categoryRail()),
          SliverToBoxAdapter(child: _sectionTitle('Featured for you', 'View all', () => setState(() => _tab = 1))),
          SliverToBoxAdapter(child: _featuredGrid()),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
    child: Row(children: [
      Container(
        width: 42, height: 42,
        decoration: BoxDecoration(color: const Color(0xFF168447), borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.shopping_basket_rounded, color: Colors.white, size: 25),
      ),
      const SizedBox(width: 10),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('LANDO', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1.1, color: Color(0xFF168447))),
        Text('HYPERMARKET', style: TextStyle(fontSize: 9, letterSpacing: 2.2, fontWeight: FontWeight.w700, color: Color(0xFF65736A))),
      ])),
      IconButton(onPressed: () => setState(() => _tab = 2), icon: const Icon(Icons.shopping_bag_outlined)),
    ]),
  );

  Widget _searchBar() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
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

  Widget _deliveryStrip() => Container(
    margin: const EdgeInsets.fromLTRB(18, 0, 18, 14),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
    decoration: BoxDecoration(color: const Color(0xFFEAF5ED), borderRadius: BorderRadius.circular(12)),
    child: const Row(children: [
      Icon(Icons.local_shipping_outlined, color: Color(0xFF168447), size: 20),
      SizedBox(width: 9),
      Expanded(child: Text('Convenient delivery, right to your door', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF245B39))),
      ),
      Icon(Icons.chevron_right, color: Color(0xFF168447)),
    ]),
  );

  Widget _hero() => Container(
    height: 184,
    margin: const EdgeInsets.symmetric(horizontal: 18),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: const LinearGradient(colors: [Color(0xFF126B39), Color(0xFF269B58)], begin: Alignment.topLeft, end: Alignment.bottomRight),
    ),
    child: Row(children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('EVERYDAY VALUE', style: TextStyle(color: Color(0xFFC8F0D4), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
        const SizedBox(height: 8),
        const Text('Good choices.\nGreat prices.', style: TextStyle(color: Colors.white, fontSize: 24, height: 1.12, fontWeight: FontWeight.w900)),
        const SizedBox(height: 12),
        FilledButton.tonal(
          style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF126B39), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
          onPressed: () => setState(() => _tab = 1),
          child: const Text('Shop now', style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ])),
      const Icon(Icons.shopping_cart_checkout_rounded, color: Color(0x66FFFFFF), size: 88),
    ]),
  );

  Widget _sectionTitle(String title, String action, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
    child: Row(children: [
      Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF1C2921)))),
      TextButton(onPressed: onTap, child: Text(action, style: const TextStyle(color: Color(0xFF168447), fontWeight: FontWeight.w700))),
    ]),
  );

  Widget _categoryRail() => SizedBox(
    height: 104,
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
            final name = (categories[index]['name'] ?? 'Shop').toString();
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() { _selectedCategoryId = int.tryParse(categories[index]['id']?.toString() ?? ''); _tab = 1; }),
              child: Container(
                width: 104,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.category_outlined, color: Color(0xFF168447), size: 27),
                  const SizedBox(height: 7),
                  Text(name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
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
        final width = (constraints.maxWidth - 46) / 2;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Wrap(
            spacing: 10,
            runSpacing: 12,
            children: products.take(8).map((product) => SizedBox(width: width, child: _productCard(product))).toList(),
          ),
        );
      });
    },
  );

  Widget _productCard(Product product) => Container(
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
    clipBehavior: Clip.antiAlias,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AspectRatio(
        aspectRatio: 1.12,
        child: product.imageUrl == null
          ? Container(color: const Color(0xFFF0F3F0), child: const Icon(Icons.image_outlined, size: 42, color: Colors.black26))
          : CachedNetworkImage(imageUrl: product.imageUrl!, fit: BoxFit.contain, placeholder: (_, _) => Container(color: const Color(0xFFF0F3F0)), errorWidget: (_, _, _) => const Icon(Icons.image_not_supported_outlined, color: Colors.black26)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(11, 9, 11, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w600)),
          const SizedBox(height: 7),
          Text('KSh ${product.displayPrice.toStringAsFixed(0)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF168447))),
          if (product.discountedPrice != null) Text('KSh ${product.price.toStringAsFixed(0)}', style: const TextStyle(fontSize: 10, decoration: TextDecoration.lineThrough, color: Colors.black45)),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailPage(productId: product.id))),
            child: const Text('View details'),
          )),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: !product.inStock ? null : () async {
              try {
                await ApiClient.instance.post('/cart/add', data: {'product_id': product.id, 'quantity': 1});
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to basket')));
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.instance.errorMessage(e))));
              }
            },
            icon: const Icon(Icons.add_shopping_cart, size: 16),
            label: Text(product.inStock ? 'Add' : 'Out of stock'),
          )),
        ]),
      ),
    ]),
  );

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
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: .68, crossAxisSpacing: 10, mainAxisSpacing: 12),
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
