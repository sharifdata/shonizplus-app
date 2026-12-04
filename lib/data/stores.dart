import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier, ValueNotifier;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/format.dart';
import '../core/storage.dart';
import 'models.dart';

final catalog = CatalogStore();
final cart = CartStore();
final auth = AuthStore();

/// Selected bottom tab of the main shell (lets any screen jump to "shop" / "cart").
final shellTab = ValueNotifier<int>(0);

/// Product catalog with an offline-first cache.
///
/// Everything shown in the shop comes from the local SQLite cache first and is
/// refreshed from the API when online, so browsing works with no connection.
class CatalogStore extends ChangeNotifier {
  List<Product> products = [];
  List<Category> categories = [];
  List<Slide> slides = [];
  List<int> bestsellerIds = [];
  List<Warehouse> warehouses = [];
  Map<String, dynamic> siteInfo = {};
  DateTime? lastSync;
  bool loading = false;
  bool offline = false;
  String? error;

  final Map<int, ProductDetail> _details = {};
  bool _prefetching = false;

  String get _wh => Prefs.warehouseCode ?? 'default';

  Future<void> loadCache() async {
    final p = await LocalStore.get('catalog:$_wh:products');
    if (p is List) products = asMapList(p).map(Product.new).toList();
    final c = await LocalStore.get('catalog:categories');
    if (c is List) categories = asMapList(c).map(Category.new).toList();
    final s = await LocalStore.get('catalog:slides');
    if (s is List) slides = asMapList(s).map(Slide.new).toList();
    final b = await LocalStore.get('catalog:$_wh:bestsellers');
    if (b is List) bestsellerIds = b.map(asInt).toList();
    final w = await LocalStore.get('catalog:warehouses');
    if (w is List) warehouses = asMapList(w).map(Warehouse.new).toList();
    final i = await LocalStore.get('catalog:site_info');
    if (i is Map) siteInfo = asMap(i);
    lastSync = await LocalStore.savedAt('catalog:$_wh:products');
    notifyListeners();
  }

  bool get stale => lastSync == null || DateTime.now().difference(lastSync!) > AppConfig.catalogMaxAge;

  Future<void> syncIfStale() async {
    if (stale) await sync();
  }

  /// Downloads the full catalog (all pages) and caches it.
  Future<void> sync({bool force = false}) async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final all = <Map<String, dynamic>>[];
      var page = 1;
      while (true) {
        final data = await Api.I.get('products/', query: {'page': page, 'page_size': 100});
        final m = asMap(data);
        all.addAll(asMapList(m['results']));
        if (m['next'] == null || page > 50) break;
        page++;
      }
      products = all.map(Product.new).toList();
      await LocalStore.put('catalog:$_wh:products', all);

      await Future.wait(<Future<void> Function()>[
        () async {
          final v = await _syncList('categories/?page_size=100', 'catalog:categories');
          categories = v.map(Category.new).toList();
        },
        () async {
          final v = await _syncList('sliders/', 'catalog:slides');
          slides = v.map(Slide.new).toList();
        },
        () async {
          final v = await _syncList('home/bestsellers/', 'catalog:$_wh:bestsellers');
          bestsellerIds = v.map((e) => asInt(e['id'])).toList();
        },
        () async {
          final v = await _syncList('warehouses/', 'catalog:warehouses');
          warehouses = v.map(Warehouse.new).toList();
        },
        () async {
          siteInfo = asMap(await Api.I.get('site-info/'));
          await LocalStore.put('catalog:site_info', siteInfo);
        },
      ].map(_quietly));

      lastSync = DateTime.now();
      offline = false;
      unawaited(_prefetchDetailsAndImages());
    } catch (e) {
      final ex = toApiException(e);
      offline = ex.offline;
      error = ex.message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  static Future<void> _quietly(Future<void> Function() task) async {
    try {
      await task();
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> _syncList(String path, String cacheKey) async {
    final data = await Api.I.get(path);
    final list = data is List ? asMapList(data) : asMapList(asMap(data)['results']);
    if (cacheKey == 'catalog:$_wh:bestsellers') {
      await LocalStore.put(cacheKey, list.map((e) => asInt(e['id'])).toList());
    } else {
      await LocalStore.put(cacheKey, list);
    }
    return list;
  }

  /// Keeps product pages and photos available offline.
  Future<void> _prefetchDetailsAndImages() async {
    if (_prefetching) return;
    _prefetching = true;
    try {
      for (final p in List<Product>.from(products)) {
        if (p.imageUrl.isNotEmpty) {
          try {
            await DefaultCacheManager().downloadFile(p.imageUrl);
          } catch (_) {}
        }
        final saved = await LocalStore.savedAt('product:$_wh:${p.id}');
        if (saved == null || DateTime.now().difference(saved) > const Duration(hours: 6)) {
          try {
            await _fetchDetail(p.id);
          } catch (e) {
            if (toApiException(e).offline) break;
          }
        }
      }
    } finally {
      _prefetching = false;
    }
  }

  Future<ProductDetail> _fetchDetail(int id) async {
    final data = asMap(await Api.I.get('products/$id/'));
    await LocalStore.put('product:$_wh:$id', data);
    final d = ProductDetail(data);
    _details[id] = d;
    return d;
  }

  ProductDetail? cachedDetail(int id) => _details[id];

  /// Cache first; refreshes from the network when possible.
  Stream<ProductDetail> detail(int id) async* {
    var emitted = false;
    final mem = _details[id];
    if (mem != null) {
      yield mem;
      emitted = true;
    } else {
      final cached = await LocalStore.get('product:$_wh:$id');
      if (cached is Map) {
        final d = ProductDetail(asMap(cached));
        _details[id] = d;
        yield d;
        emitted = true;
      }
    }
    try {
      yield await _fetchDetail(id);
    } catch (e) {
      if (!emitted) rethrow;
    }
  }

  Product? byId(int id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Product> get discounted => products.where((p) => p.hasDiscount && p.inStock).toList()
    ..sort((a, b) => b.discountPercent.compareTo(a.discountPercent));

  List<Product> get newest => products.where((p) => p.isNew).toList();

  List<Product> get featured => products.where((p) => p.isFeatured).toList();

  List<Product> get bestsellers {
    final list = <Product>[];
    for (final id in bestsellerIds) {
      final p = byId(id);
      if (p != null) list.add(p);
    }
    if (list.isEmpty) return products.where((p) => p.isBestseller).toList();
    return list;
  }

  List<Category> get rootCategories {
    final withProducts = categories.where((c) => c.active && productsIn(c).isNotEmpty).toList();
    final ids = withProducts.map((c) => c.id).toSet();
    return withProducts.where((c) => c.parentId == null || !ids.contains(c.parentId)).toList()
      ..sort((a, b) => productsIn(b).length.compareTo(productsIn(a).length));
  }

  List<Category> childrenOf(Category c) =>
      categories.where((x) => x.parentId == c.id && x.active && productsIn(x).isNotEmpty).toList();

  Set<String> _namesUnder(Category c, [int depth = 0]) {
    final names = {c.name};
    if (depth > 5) return names;
    for (final child in categories.where((x) => x.parentId == c.id)) {
      names.addAll(_namesUnder(child, depth + 1));
    }
    return names;
  }

  List<Product> productsIn(Category c) {
    final names = _namesUnder(c);
    return products.where((p) => names.contains(p.category)).toList();
  }

  /// Product categories as they appear on products (always non-empty when the catalog is).
  List<String> get productCategoryNames {
    final counts = <String, int>{};
    for (final p in products) {
      if (p.category.isNotEmpty) counts[p.category] = (counts[p.category] ?? 0) + 1;
    }
    final names = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return names;
  }

  List<Product> search(String query) {
    final q = normalizeFa(query);
    if (q.isEmpty) return [];
    final tokens = q.split(' ').where((t) => t.isNotEmpty).toList();
    final hits = products.where((p) => tokens.every(p.searchText.contains)).toList();
    hits.sort((a, b) {
      final an = normalizeFa(a.name).startsWith(tokens.first) ? 0 : 1;
      final bn = normalizeFa(b.name).startsWith(tokens.first) ? 0 : 1;
      if (an != bn) return an - bn;
      if (a.inStock != b.inStock) return a.inStock ? -1 : 1;
      return 0;
    });
    return hits;
  }

  Future<void> setLocation(String city, Warehouse w) async {
    await Prefs.setStr('city', city);
    await Prefs.setStr('warehouse_code', w.code);
    await Prefs.setStr('warehouse_name', w.name);
    _details.clear();
    lastSync = null;
    await loadCache();
    notifyListeners();
    await sync(force: true);
  }
}

class AuthStore extends ChangeNotifier {
  Map<String, dynamic> user = {};

  bool get loggedIn => Prefs.access != null && Prefs.refresh != null;
  String get phone => asStr(user['phone']);
  String get displayName {
    final n = '${asStr(user['first_name'])} ${asStr(user['last_name'])}'.trim();
    return n.isNotEmpty ? n : (phone.isNotEmpty ? fa(phone) : 'کاربر شونیز پلاس');
  }

  Future<void> load() async {
    final u = await LocalStore.get('auth:user');
    if (u is Map) user = asMap(u);
    Api.I.onSessionExpired = () {
      user = {};
      notifyListeners();
    };
  }

  Future<int> requestOtp(String phone) async {
    final data = asMap(await Api.I.post('auth/sms/', {'phone': phone}));
    return asInt(data['cooldown_seconds']);
  }

  Future<int> resendOtp(String phone) async {
    final data = asMap(await Api.I.post('auth/sms/resend/', {'phone': phone}));
    return asInt(data['cooldown_seconds']);
  }

  Future<void> verify(String phone, String code) async {
    final data = asMap(await Api.I.post('auth/sms/verify/', {
      'phone': phone,
      'code': code,
      if (Prefs.cartKey != null) 'cart_key': Prefs.cartKey,
    }));
    await Prefs.setStr('access', asStr(data['access']));
    await Prefs.setStr('refresh', asStr(data['refresh']));
    user = asMap(data['user']);
    await LocalStore.put('auth:user', user);
    // The guest cart was merged server-side; the user's own cart is used from now on.
    await Prefs.setStr('cart_key', null);
    notifyListeners();
    unawaited(cart.refresh());
    unawaited(refreshProfile());
  }

  Future<void> refreshProfile() async {
    if (!loggedIn) return;
    try {
      final p = asMap(await Api.I.get('profile/'));
      user = {...user, ...p};
      await LocalStore.put('auth:user', user);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateProfile(Map<String, dynamic> fields) async {
    final p = asMap(await Api.I.patch('profile/', fields));
    user = {...user, ...p};
    await LocalStore.put('auth:user', user);
    notifyListeners();
  }

  Future<void> logout() async {
    await Prefs.setStr('access', null);
    await Prefs.setStr('refresh', null);
    await Prefs.setStr('cart_key', null);
    await Api.I.clearCookies();
    await LocalStore.removePrefix('auth:');
    await LocalStore.removePrefix('user:');
    await LocalStore.remove('cart');
    user = {};
    cart.reset();
    notifyListeners();
  }
}

class CartStore extends ChangeNotifier {
  CartData? data;
  bool loading = false;
  final Set<int> busy = {};

  int get count => data?.totalQuantity ?? 0;
  int qtyOf(int variantId) => data?.qtyOf(variantId) ?? 0;

  Future<void> loadCache() async {
    final c = await LocalStore.get('cart');
    if (c is Map) data = CartData(asMap(c));
    notifyListeners();
  }

  void reset() {
    data = null;
    notifyListeners();
  }

  Future<void> _apply(dynamic payload) async {
    final m = asMap(payload);
    if (m.isEmpty) return;
    data = CartData(m);
    if (!auth.loggedIn && data!.cartKey != null && data!.cartKey!.isNotEmpty) {
      await Prefs.setStr('cart_key', data!.cartKey);
    }
    await LocalStore.put('cart', m);
  }

  Future<void> refresh() async {
    loading = true;
    notifyListeners();
    try {
      await _apply(await Api.I.get('cart/'));
    } catch (_) {
      // keep the cached cart when offline
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _mutate(int variantId, Future<dynamic> Function() call) async {
    busy.add(variantId);
    notifyListeners();
    try {
      await _apply(await call());
    } finally {
      busy.remove(variantId);
      notifyListeners();
    }
  }

  Future<void> add(int variantId, {int quantity = 1}) {
    final current = qtyOf(variantId);
    if (current > 0) return setQty(variantId, current + quantity);
    return _mutate(variantId, () => Api.I.post('cart/items/', {'variant_id': variantId, 'quantity': quantity}));
  }

  Future<void> setQty(int variantId, int quantity) {
    if (quantity <= 0) return remove(variantId);
    return _mutate(variantId, () => Api.I.patch('cart/items/$variantId/', {'quantity': quantity}));
  }

  Future<void> remove(int variantId) => _mutate(variantId, () => Api.I.delete('cart/items/$variantId/'));

  Future<void> applyCoupon(String code) async {
    await _apply(await Api.I.post('cart/coupon/', {'code': en(code.trim())}));
    notifyListeners();
  }

  Future<void> removeCoupon() async {
    await _apply(await Api.I.delete('cart/coupon/'));
    notifyListeners();
  }
}
