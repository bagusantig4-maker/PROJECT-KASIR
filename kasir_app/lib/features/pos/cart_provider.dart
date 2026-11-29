import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kasirku/data/repositories/product_repository.dart';
import 'package:kasirku/data/repositories/transaction_repository.dart';

/// Model baris item di dalam keranjang belanja.
class CartItem {
  final ProductWithDetails product;
  final ProductVariantWithStock variant;
  final int qty; // dalam satuan seperseribu (1000 = 1 unit / pcs / kg)
  final int? manualUnitPrice; // harga satuan kustom yang diinput manual oleh kasir (nullable)
  final int discount; // potongan harga per item dalam nominal rupiah
  final String? customItemName; // nama kustom jika item manual bebas (ongkir, titipan, jasa)

  const CartItem({
    required this.product,
    required this.variant,
    this.qty = 1000,
    this.manualUnitPrice,
    this.discount = 0,
    this.customItemName,
  });

  /// Harga satuan yang berlaku untuk item ini:
  /// - Jika ada harga kustom manual kasir (`manualUnitPrice`), gunakan itu.
  /// - Jika tidak, periksa tier harga grosir (`variant.priceTiers`): jika ada tier dengan
  ///   `minQty <= qty`, ambil harga grosir terbaik (harga satuan terendah).
  /// - Jika tidak ada tier yang memenuhi, gunakan harga standar varian (`variant.variant.price`).
  int get effectiveUnitPrice {
    if (manualUnitPrice != null) {
      return manualUnitPrice!;
    }
    if (variant.priceTiers.isNotEmpty) {
      final eligibleTiers = variant.priceTiers.where((t) => qty >= t.minQty).toList();
      if (eligibleTiers.isNotEmpty) {
        // Ambil harga grosir terbaik (harga satuan terendah yang berlaku)
        return eligibleTiers.map((t) => t.price).reduce((a, b) => a < b ? a : b);
      }
    }
    return variant.variant.price;
  }

  /// Subtotal sebelum diskon baris: (effectiveUnitPrice * qty / 1000).round()
  int get subtotal => (effectiveUnitPrice * qty / 1000).round();

  /// Total baris item setelah dikurangi diskon item: (subtotal - discount).clamp(0, double.infinity).toInt()
  int get lineTotal => (subtotal - discount).clamp(0, double.infinity).toInt();

  /// Mengonversi CartItem menjadi CheckoutItem DTO untuk proses checkout database.
  CheckoutItem toCheckoutItem() {
    final vName = variant.name.trim();
    final pName = product.name.trim();
    final fullName = (customItemName != null && customItemName!.isNotEmpty)
        ? customItemName!
        : ((vName.isEmpty || vName == 'Standar' || vName == pName || vName == 'Manual')
            ? pName
            : '$pName - $vName');

    return CheckoutItem(
      variantId: variant.id,
      nameSnapshot: fullName,
      unitSnapshot: product.unit,
      qty: qty,
      unitPrice: effectiveUnitPrice,
      costPrice: variant.costPrice,
      discount: discount,
      lineTotal: lineTotal,
      trackStock: variant.trackStock,
    );
  }

  CartItem copyWith({
    ProductWithDetails? product,
    ProductVariantWithStock? variant,
    int? qty,
    int? manualUnitPrice,
    bool clearManualPrice = false,
    int? discount,
    String? customItemName,
  }) {
    return CartItem(
      product: product ?? this.product,
      variant: variant ?? this.variant,
      qty: qty ?? this.qty,
      manualUnitPrice: clearManualPrice ? null : (manualUnitPrice ?? this.manualUnitPrice),
      discount: discount ?? this.discount,
      customItemName: customItemName ?? this.customItemName,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CartItem &&
          runtimeType == other.runtimeType &&
          product.id == other.product.id &&
          variant.id == other.variant.id &&
          qty == other.qty &&
          manualUnitPrice == other.manualUnitPrice &&
          discount == other.discount &&
          customItemName == other.customItemName;

  @override
  int get hashCode =>
      product.id.hashCode ^
      variant.id.hashCode ^
      qty.hashCode ^
      manualUnitPrice.hashCode ^
      discount.hashCode ^
      customItemName.hashCode;
}

/// State keranjang belanja aktif pada sesi POS Kasirku.
class CartState {
  final List<CartItem> items;
  final int orderDiscount; // Diskon per nota dalam nominal rupiah
  final double orderDiscountPercent; // Diskon per nota dalam persentase (opsional)
  final int taxRatePercent; // Tarif pajak nota dalam persen (default 0)
  final String? customerId; // ID pelanggan terpilih (opsional)
  final String? note; // Catatan tambahan untuk transaksi

  const CartState({
    this.items = const [],
    this.orderDiscount = 0,
    this.orderDiscountPercent = 0.0,
    this.taxRatePercent = 0,
    this.customerId,
    this.note,
  });

  /// Subtotal seluruh baris item: sum of item.lineTotal
  int get subtotal => items.fold(0, (sum, item) => sum + item.lineTotal);

  /// Subtotal kotor sebelum diskon item: sum of item.subtotal
  int get rawSubtotal => items.fold(0, (sum, item) => sum + item.subtotal);

  /// Total potongan diskon dari masing-masing baris item
  int get itemDiscountTotal => items.fold(0, (sum, item) => sum + item.discount);

  /// Total seluruh diskon (diskon nota + diskon item)
  int get discountTotal => orderDiscount + itemDiscountTotal;

  /// Total pajak dihitung dari subtotal: (subtotal * taxRatePercent / 100).round()
  int get taxTotal => (subtotal * taxRatePercent / 100).round();

  /// Total akhir tagihan transaksi: max(0, subtotal - orderDiscount + taxTotal)
  int get total => max(0, subtotal - orderDiscount + taxTotal);

  /// Jumlah baris item unik di keranjang
  int get itemCount => items.length;

  /// Total kuantitas barang dalam keranjang (satuan seperseribu)
  int get totalQty => items.fold(0, (sum, item) => sum + item.qty);

  /// Apakah keranjang sedang kosong
  bool get isEmpty => items.isEmpty;

  /// Apakah keranjang memiliki item
  bool get isNotEmpty => items.isNotEmpty;

  /// Mengonversi seluruh item keranjang menjadi daftar CheckoutItem
  List<CheckoutItem> toCheckoutItems() => items.map((i) => i.toCheckoutItem()).toList();

  CartState copyWith({
    List<CartItem>? items,
    int? orderDiscount,
    double? orderDiscountPercent,
    int? taxRatePercent,
    String? customerId,
    bool clearCustomer = false,
    String? note,
    bool clearNote = false,
  }) {
    return CartState(
      items: items ?? this.items,
      orderDiscount: orderDiscount ?? this.orderDiscount,
      orderDiscountPercent: orderDiscountPercent ?? this.orderDiscountPercent,
      taxRatePercent: taxRatePercent ?? this.taxRatePercent,
      customerId: clearCustomer ? null : (customerId ?? this.customerId),
      note: clearNote ? null : (note ?? this.note),
    );
  }
}

/// StateNotifier untuk mengelola aksi dan manipulasi keranjang POS Kasirku.
class CartNotifier extends StateNotifier<CartState> {
  CartNotifier([CartState? initialState]) : super(initialState ?? const CartState());

  /// Menambahkan produk dan varian ke keranjang.
  /// Jika varian sudah ada di keranjang (dan nama custom sama), kuantitasnya akan ditambahkan.
  void addItem(
    ProductWithDetails product,
    ProductVariantWithStock variant, [
    int qty = 1000,
    String? customName,
    int? manualPrice,
  ]) {
    final existingIndex = state.items.indexWhere(
      (i) => i.variant.id == variant.id && i.customItemName == customName,
    );
    if (existingIndex >= 0) {
      final existing = state.items[existingIndex];
      final updatedList = List<CartItem>.from(state.items);
      updatedList[existingIndex] = existing.copyWith(
        product: product,
        variant: variant,
        qty: existing.qty + qty,
        manualUnitPrice: manualPrice ?? existing.manualUnitPrice,
      );
      state = state.copyWith(items: updatedList);
    } else {
      final newItem = CartItem(
        product: product,
        variant: variant,
        qty: qty,
        customItemName: customName,
        manualUnitPrice: manualPrice,
      );
      state = state.copyWith(items: [...state.items, newItem]);
    }
  }

  /// Memperbarui kuantitas item pada indeks tertentu di keranjang.
  void updateQtyByIndex(int index, int newQty) {
    if (index < 0 || index >= state.items.length) return;
    if (newQty <= 0) {
      removeItemByIndex(index);
      return;
    }
    final updatedList = List<CartItem>.from(state.items);
    updatedList[index] = updatedList[index].copyWith(qty: newQty);
    state = state.copyWith(items: updatedList);
  }

  /// Menghapus item pada indeks tertentu dari keranjang.
  void removeItemByIndex(int index) {
    if (index < 0 || index >= state.items.length) return;
    final updatedList = List<CartItem>.from(state.items)..removeAt(index);
    state = state.copyWith(items: updatedList);
  }

  /// Memperbarui kuantitas varian tertentu.
  /// Jika `newQty <= 0`, item tersebut otomatis dihapus dari keranjang.
  void updateQty(String variantId, int newQty) {
    if (newQty <= 0) {
      removeItem(variantId);
      return;
    }
    final updatedList = state.items.map((item) {
      if (item.variant.id == variantId) {
        return item.copyWith(qty: newQty);
      }
      return item;
    }).toList();
    state = state.copyWith(items: updatedList);
  }

  /// Menghapus item dari keranjang berdasarkan ID varian.
  void removeItem(String variantId) {
    final updatedList = state.items.where((i) => i.variant.id != variantId).toList();
    state = state.copyWith(items: updatedList);
  }

  /// Mengatur diskon nominal rupiah untuk baris item tertentu.
  void setItemDiscount(String variantId, int discount) {
    final clampedDiscount = discount < 0 ? 0 : discount;
    final updatedList = state.items.map((item) {
      if (item.variant.id == variantId) {
        return item.copyWith(discount: clampedDiscount);
      }
      return item;
    }).toList();
    state = state.copyWith(items: updatedList);
  }

  /// Mengatur harga satuan manual untuk varian tertentu (jika kasir menimpa harga normal).
  void setManualUnitPrice(String variantId, int? manualPrice) {
    final updatedList = state.items.map((item) {
      if (item.variant.id == variantId) {
        return item.copyWith(
          manualUnitPrice: manualPrice,
          clearManualPrice: manualPrice == null,
        );
      }
      return item;
    }).toList();
    state = state.copyWith(items: updatedList);
  }

  /// Mengatur diskon per nota dalam nominal rupiah.
  void setOrderDiscount(int discount) {
    final clampedDiscount = discount < 0 ? 0 : discount;
    state = state.copyWith(
      orderDiscount: clampedDiscount,
      orderDiscountPercent: 0.0,
    );
  }

  /// Mengatur diskon per nota dalam persentase (misal 10.0 untuk 10%).
  void setOrderDiscountPercent(double percent) {
    final clampedPercent = percent.clamp(0.0, 100.0);
    final discountNominal = (state.subtotal * (clampedPercent / 100.0)).round();
    state = state.copyWith(
      orderDiscount: discountNominal,
      orderDiscountPercent: clampedPercent,
    );
  }

  /// Mengatur tarif persentase pajak per nota (0 - 100%).
  void setTaxRate(int taxRatePercent) {
    state = state.copyWith(taxRatePercent: taxRatePercent.clamp(0, 100));
  }

  /// Mengatur pelanggan untuk transaksi saat ini.
  void setCustomer(String? customerId) {
    state = state.copyWith(
      customerId: customerId,
      clearCustomer: customerId == null,
    );
  }

  /// Mengatur catatan nota transaksi.
  void setNote(String? note) {
    state = state.copyWith(
      note: note,
      clearNote: note == null,
    );
  }

  /// Memuat daftar item ke keranjang (misalnya saat memulihkan draf pesanan).
  void loadItems({
    required List<CartItem> items,
    int orderDiscount = 0,
    int taxRatePercent = 0,
    String? customerId,
    String? note,
  }) {
    state = CartState(
      items: items,
      orderDiscount: orderDiscount,
      taxRatePercent: taxRatePercent,
      customerId: customerId,
      note: note,
    );
  }

  /// Mengosongkan seluruh keranjang belanja.
  void clearCart() {
    state = const CartState();
  }
}

/// Provider state keranjang belanja aktif POS Kasirku.
final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  return CartNotifier();
});
