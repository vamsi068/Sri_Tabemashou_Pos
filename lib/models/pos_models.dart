class PosAuthSession {
  const PosAuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.email,
    required this.displayName,
    required this.roleLabel,
    this.userId = '',
    this.role = 'admin',
    this.jobTitle = 'Owner / Admin',
    this.passwordChanged = true,
    this.clientIp = '',
    this.verifiedBy = 'Admin • Unrestricted Anywhere',
    this.needsSecuritySqlSetup = false,
  });

  final String accessToken;
  final String refreshToken;
  final String email;
  final String displayName;
  final String roleLabel;
  final String userId;
  final String role;
  final String jobTitle;
  final bool passwordChanged;
  final String clientIp;
  final String verifiedBy;
  final bool needsSecuritySqlSetup;

  bool get isAdmin => role.toLowerCase() == 'admin';

  PosAuthSession copyWith({
    String? accessToken,
    String? refreshToken,
    String? email,
    String? displayName,
    String? roleLabel,
    String? userId,
    String? role,
    String? jobTitle,
    bool? passwordChanged,
    String? clientIp,
    String? verifiedBy,
    bool? needsSecuritySqlSetup,
  }) {
    return PosAuthSession(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      roleLabel: roleLabel ?? this.roleLabel,
      userId: userId ?? this.userId,
      role: role ?? this.role,
      jobTitle: jobTitle ?? this.jobTitle,
      passwordChanged: passwordChanged ?? this.passwordChanged,
      clientIp: clientIp ?? this.clientIp,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      needsSecuritySqlSetup: needsSecuritySqlSetup ?? this.needsSecuritySqlSetup,
    );
  }

  Map<String, dynamic> toJson() => {
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'email': email,
        'display_name': displayName,
        'role_label': roleLabel,
        'user_id': userId,
        'role': role,
        'job_title': jobTitle,
        'password_changed': passwordChanged,
        'client_ip': clientIp,
        'verified_by': verifiedBy,
        'needs_security_sql_setup': needsSecuritySqlSetup,
      };

  factory PosAuthSession.fromJson(Map<String, dynamic> json) {
    return PosAuthSession(
      accessToken: (json['access_token'] ?? '').toString(),
      refreshToken: (json['refresh_token'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      displayName: (json['display_name'] ?? 'Admin').toString(),
      roleLabel: (json['role_label'] ?? 'Admin • Unrestricted').toString(),
      userId: (json['user_id'] ?? '').toString(),
      role: (json['role'] ?? 'staff').toString(),
      jobTitle: (json['job_title'] ?? 'Staff').toString(),
      passwordChanged: (json['password_changed'] as bool?) ?? true,
      clientIp: (json['client_ip'] ?? '').toString(),
      verifiedBy: (json['verified_by'] ?? '').toString(),
      needsSecuritySqlSetup:
          (json['needs_security_sql_setup'] as bool?) ?? false,
    );
  }
}

class PosStaffMember {
  const PosStaffMember({
    required this.userId,
    required this.email,
    required this.fullName,
    required this.role,
    required this.jobTitle,
    required this.isActive,
    this.passwordChangedAt,
    this.lastLoginAt,
    this.lastLoginIp = '',
    this.createdAt,
  });

  final String userId;
  final String email;
  final String fullName;
  final String role;
  final String jobTitle;
  final bool isActive;
  final DateTime? passwordChangedAt;
  final DateTime? lastLoginAt;
  final String lastLoginIp;
  final DateTime? createdAt;

  bool get isAdmin => role.toLowerCase() == 'admin';

  factory PosStaffMember.fromJson(Map<String, dynamic> json) {
    return PosStaffMember(
      userId: (json['user_id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Staff').toString(),
      role: (json['role'] ?? 'staff').toString(),
      jobTitle: (json['job_title'] ?? 'Cashier').toString(),
      isActive: (json['is_active'] as bool?) ?? true,
      passwordChangedAt: json['password_changed_at'] != null
          ? DateTime.tryParse(json['password_changed_at'].toString())?.toLocal()
          : null,
      lastLoginAt: json['last_login_at'] != null
          ? DateTime.tryParse(json['last_login_at'].toString())?.toLocal()
          : null,
      lastLoginIp: (json['last_login_ip'] ?? '').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }
}

class PosLoginLogEntry {
  const PosLoginLogEntry({
    required this.id,
    required this.email,
    required this.role,
    required this.clientIp,
    required this.wifiMatched,
    required this.gpsMatched,
    required this.allowed,
    required this.reason,
    required this.createdAt,
    this.distanceMeters,
  });

  final int id;
  final String email;
  final String role;
  final String clientIp;
  final double? distanceMeters;
  final bool wifiMatched;
  final bool gpsMatched;
  final bool allowed;
  final String reason;
  final DateTime createdAt;

  factory PosLoginLogEntry.fromJson(Map<String, dynamic> json) {
    return PosLoginLogEntry(
      id: (json['id'] as num?)?.toInt() ?? 0,
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'staff').toString(),
      clientIp: (json['client_ip'] ?? '').toString(),
      distanceMeters: (json['distance_meters'] as num?)?.toDouble(),
      wifiMatched: (json['wifi_matched'] as bool?) ?? false,
      gpsMatched: (json['gps_matched'] as bool?) ?? false,
      allowed: (json['allowed'] as bool?) ?? false,
      reason: (json['reason'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['created_at'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
    );
  }
}

class PosRestaurantProfile {
  const PosRestaurantProfile({
    this.brandName = 'Sri Tabemashou',
    this.tagline = 'JAPANESE • THAI • INDO-CHINESE',
    this.city = 'Vijayawada',
    this.establishedYear = '2018',
    this.address =
        '59A-20-11/4, Tangellamudivari Street, Gurunanak Colony, Vijayawada, Andhra Pradesh - 520007',
    this.openHours = 'Open Daily 11 AM – 11 PM',
    this.phonePrimary = '+91 88859 99948',
    this.email = 'sritabemashou@gmail.com',
    this.guestRating = 4.9,
  });

  final String brandName;
  final String tagline;
  final String city;
  final String establishedYear;
  final String address;
  final String openHours;
  final String phonePrimary;
  final String email;
  final double guestRating;

  factory PosRestaurantProfile.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PosRestaurantProfile();
    final rawBrand = (json['brand_name'] ?? '').toString().trim();
    return PosRestaurantProfile(
      brandName: rawBrand.isEmpty ? 'Sri Tabemashou' : rawBrand,
      tagline: (json['tagline'] ?? 'JAPANESE • THAI • INDO-CHINESE').toString(),
      city: (json['city'] ?? 'Vijayawada').toString(),
      establishedYear: (json['established_year'] ?? '2018').toString(),
      address: (json['address'] ??
              '59A-20-11/4, Tangellamudivari Street, Gurunanak Colony, Vijayawada, Andhra Pradesh - 520007')
          .toString(),
      openHours: (json['open_hours'] ?? 'Open Daily 11 AM – 11 PM').toString(),
      phonePrimary: (json['phone_primary'] ?? '+91 88859 99948').toString(),
      email: (json['email_reservations'] ?? 'sritabemashou@gmail.com').toString(),
      guestRating: (json['guest_rating'] as num?)?.toDouble() ?? 4.9,
    );
  }
}

class PosMenuItem {
  const PosMenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.imageUrl,
    required this.isVeg,
    required this.isAvailable,
    required this.isBestseller,
    required this.badge,
    required this.serves,
    required this.spiceLevel,
    required this.sortOrder,
    this.rating = 4.8,
    this.reviewCount = '100+',
  });

  final String id;
  final String name;
  final String category;
  final double price;
  final String description;
  final String imageUrl;
  final bool isVeg;
  final bool isAvailable;
  final bool isBestseller;
  final String badge;
  final String serves;
  final int spiceLevel;
  final int sortOrder;
  final double rating;
  final String reviewCount;

  String get formattedPrice =>
      price == price.roundToDouble() ? '₹${price.toInt()}' : '₹${price.toStringAsFixed(2)}';

  factory PosMenuItem.fromJson(Map<String, dynamic> json) {
    return PosMenuItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? 'General').toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      description: (json['description'] ?? '').toString(),
      imageUrl: (json['image_url'] ?? '').toString().trim(),
      isVeg: (json['is_veg'] as bool?) ?? false,
      isAvailable: (json['is_available'] as bool?) ?? true,
      isBestseller: (json['is_bestseller'] as bool?) ?? false,
      badge: (json['badge'] ?? '').toString(),
      serves: (json['serves'] ?? 'Serves 1-2').toString(),
      spiceLevel: (json['spice_level'] as num?)?.toInt() ?? 1,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 100,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      reviewCount: (json['review_count'] ?? '100+').toString(),
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'name': name.trim(),
        'category': category.trim(),
        'price': price,
        'description': description.trim(),
        'image_url': imageUrl.trim(),
        'is_veg': isVeg,
        'is_available': isAvailable,
        'is_bestseller': isBestseller,
        'badge': badge.trim(),
        'serves': serves.trim().isEmpty ? 'Serves 1-2' : serves.trim(),
        'spice_level': spiceLevel.clamp(0, 3),
        'sort_order': sortOrder,
        'rating': rating,
        'review_count': reviewCount,
      };
}

class PosOrderItem {
  const PosOrderItem({
    required this.id,
    required this.name,
    required this.qty,
    required this.unitPrice,
  });

  final String id;
  final String name;
  final int qty;
  final double unitPrice;

  double get lineTotal => unitPrice * qty;

  factory PosOrderItem.fromJson(Map<String, dynamic> json) {
    return PosOrderItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Dish').toString(),
      qty: (json['qty'] as num?)?.toInt() ?? 1,
      unitPrice: (json['unit_price'] as num?)?.toDouble() ??
          (json['price'] as num?)?.toDouble() ??
          0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'qty': qty,
        'unit_price': unitPrice,
      };
}

class PosOrder {
  const PosOrder({
    required this.id,
    required this.orderNumber,
    required this.customerName,
    required this.customerPhone,
    required this.items,
    required this.subtotalAmount,
    required this.serviceCharge,
    required this.taxAmount,
    required this.discountAmount,
    required this.totalAmount,
    required this.notes,
    required this.status,
    required this.orderType,
    required this.tableLabel,
    required this.source,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.createdAt,
  });

  final String id;
  final String orderNumber;
  final String customerName;
  final String customerPhone;
  final List<PosOrderItem> items;
  final double subtotalAmount;
  final double serviceCharge;
  final double taxAmount;
  final double discountAmount;
  final double totalAmount;
  final String notes;
  final String status;
  final String orderType;
  final String tableLabel;
  final String source;
  final String paymentMethod;
  final String paymentStatus;
  final DateTime createdAt;

  bool get isWebOrder => source == 'web' || orderType == 'Online';
  int get totalItemCount => items.fold(0, (s, i) => s + i.qty);

  String get displayStatus {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'New';
      case 'preparing':
        return 'Preparing';
      case 'ready':
        return 'Ready';
      case 'served':
        return 'Served';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  String get initials {
    final parts = customerName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'G';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory PosOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final parsedItems = rawItems is List
        ? rawItems.whereType<Map<String, dynamic>>().map(PosOrderItem.fromJson).toList()
        : <PosOrderItem>[];

    final idStr = (json['id'] ?? '').toString();
    final shortCode = idStr.length >= 4 ? idStr.substring(0, 4).toUpperCase() : '0000';
    final total = (json['total_amount'] as num?)?.toDouble() ?? 0.0;
    final sub = (json['subtotal_amount'] as num?)?.toDouble();

    return PosOrder(
      id: idStr,
      orderNumber: (json['order_number'] ?? '#ST-$shortCode').toString(),
      customerName: (json['customer_name'] ?? 'Guest').toString(),
      customerPhone: (json['customer_phone'] ?? '').toString(),
      items: parsedItems,
      subtotalAmount: (sub != null && sub > 0) ? sub : total,
      serviceCharge: (json['service_charge'] as num?)?.toDouble() ?? 0.0,
      taxAmount: (json['tax_amount'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discount_amount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: total,
      notes: (json['notes'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      orderType: (json['order_type'] ?? 'Online').toString(),
      tableLabel: (json['table_label'] ?? '').toString(),
      source: (json['source'] ?? 'web').toString(),
      paymentMethod: (json['payment_method'] ?? 'Unpaid').toString(),
      paymentStatus: (json['payment_status'] ?? 'unpaid').toString(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString())?.toLocal() ?? DateTime.now(),
    );
  }
}

class PosTableModel {
  const PosTableModel({
    required this.id,
    required this.label,
    required this.seats,
    required this.zone,
    required this.status,
    required this.guestCount,
    required this.activeOrderRef,
    required this.activeAmount,
    required this.sortOrder,
    this.floorName = 'Ground Floor',
    this.assignedServer = '',
    this.reservationName = '',
    this.reservationTime = '',
    this.reservationNotes = '',
    this.seatedAt,
  });

  final String id;
  final String label;
  final int seats;
  final String zone;
  final String floorName;
  final String status;
  final int guestCount;
  final String assignedServer;
  final String activeOrderRef;
  final double activeAmount;
  final String reservationName;
  final String reservationTime;
  final String reservationNotes;
  final int sortOrder;
  final DateTime? seatedAt;

  String get normalizedStatus => status == 'Available' ? 'Free' : status;
  bool get isFree => normalizedStatus == 'Free';

  factory PosTableModel.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'Free').toString();
    return PosTableModel(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? json['id'] ?? '').toString(),
      seats: (json['seats'] as num?)?.toInt() ?? 4,
      zone: (json['zone'] ?? 'Main Hall').toString(),
      floorName: (json['floor_name'] ?? 'Ground Floor').toString(),
      status: rawStatus == 'Available' ? 'Free' : rawStatus,
      guestCount: (json['guest_count'] as num?)?.toInt() ?? 0,
      assignedServer: (json['assigned_server'] ?? '').toString(),
      activeOrderRef: (json['active_order_ref'] ?? '').toString(),
      activeAmount: (json['active_amount'] as num?)?.toDouble() ?? 0.0,
      reservationName: (json['reservation_name'] ?? '').toString(),
      reservationTime: (json['reservation_time'] ?? '').toString(),
      reservationNotes: (json['reservation_notes'] ?? '').toString(),
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 1,
      seatedAt: json['seated_at'] != null
          ? DateTime.tryParse(json['seated_at'].toString())?.toLocal()
          : null,
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'label': label.trim(),
        'seats': seats.clamp(1, 24),
        'zone': zone.trim(),
        'floor_name': floorName.trim().isEmpty ? 'Ground Floor' : floorName.trim(),
        'status': normalizedStatus,
        'guest_count': guestCount,
        'assigned_server': assignedServer.trim(),
        'active_order_ref': activeOrderRef.trim(),
        'active_amount': activeAmount,
        'reservation_name': reservationName.trim(),
        'reservation_time': reservationTime.trim(),
        'reservation_notes': reservationNotes.trim(),
        'sort_order': sortOrder,
      };
}

class PosPrinterModel {
  const PosPrinterModel({
    required this.id,
    required this.name,
    required this.model,
    required this.connectionInfo,
    required this.station,
    required this.isOnline,
    this.sortOrder = 1,
  });

  final String id;
  final String name;
  final String model;
  final String connectionInfo;
  final String station;
  final bool isOnline;
  final int sortOrder;

  factory PosPrinterModel.fromJson(Map<String, dynamic> json) {
    return PosPrinterModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Printer').toString(),
      model: (json['model'] ?? 'Thermal 80mm').toString(),
      connectionInfo: (json['connection_info'] ?? 'USB').toString(),
      station: (json['station'] ?? 'Counter').toString(),
      isOnline: (json['is_online'] as bool?) ?? true,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'name': name.trim(),
        'model': model.trim(),
        'connection_info': connectionInfo.trim(),
        'station': station.trim(),
        'is_online': isOnline,
        'sort_order': sortOrder,
      };

  PosPrinterModel copyWith({
    String? name,
    String? model,
    String? connectionInfo,
    String? station,
    bool? isOnline,
    int? sortOrder,
  }) =>
      PosPrinterModel(
        id: id,
        name: name ?? this.name,
        model: model ?? this.model,
        connectionInfo: connectionInfo ?? this.connectionInfo,
        station: station ?? this.station,
        isOnline: isOnline ?? this.isOnline,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}

class PosInventoryItem {
  const PosInventoryItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.sku,
    required this.quantity,
    required this.maxQuantity,
    required this.reorderLevel,
    required this.unit,
    this.supplier = '',
    this.unitCost = 0,
    this.imageUrl = '',
    this.updatedAt,
  });

  final String id;
  final String name;
  final String subtitle;
  final String category;
  final String supplier;
  final String sku;
  final double quantity;
  final double maxQuantity;
  final double reorderLevel;
  final String unit;
  final double unitCost;
  final String imageUrl;
  final DateTime? updatedAt;

  double get stockValue => quantity * unitCost;
  double get ratio =>
      maxQuantity > 0 ? (quantity / maxQuantity).clamp(0.0, 1.0) : 0.0;

  String get stockStatus {
    if (quantity <= 0) return 'Out of Stock';
    if (quantity <= reorderLevel * 0.5) return 'Critical';
    if (quantity <= reorderLevel) return 'Low Stock';
    return 'In Stock';
  }

  factory PosInventoryItem.fromJson(Map<String, dynamic> json) {
    return PosInventoryItem(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      category: (json['category'] ?? 'Dry Goods').toString(),
      supplier: (json['supplier'] ?? '').toString(),
      sku: (json['sku'] ?? '').toString(),
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0.0,
      maxQuantity: (json['max_quantity'] as num?)?.toDouble() ?? 50.0,
      reorderLevel: (json['reorder_level'] as num?)?.toDouble() ?? 10.0,
      unit: (json['unit'] ?? 'kg').toString(),
      unitCost: (json['unit_cost'] as num?)?.toDouble() ?? 0.0,
      imageUrl: (json['image_url'] ?? '').toString(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())?.toLocal()
          : null,
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'name': name.trim(),
        'subtitle': subtitle.trim(),
        'category': category.trim(),
        'supplier': supplier.trim(),
        'sku': sku.trim().toUpperCase(),
        'quantity': quantity,
        'max_quantity': maxQuantity,
        'reorder_level': reorderLevel,
        'unit': unit.trim(),
        'unit_cost': unitCost,
        'image_url': imageUrl.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
}

class PosCustomerModel {
  const PosCustomerModel({
    required this.id,
    required this.fullName,
    required this.phone,
    this.email = '',
    this.tier = 'New',
    this.loyaltyPoints = 0,
    this.pointsRedeemed = 0,
    this.visitsCount = 0,
    this.totalSpent = 0,
    this.preferences = '',
    this.birthday = '',
    this.lastVisitAt,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String phone;
  final String email;
  final String tier;
  final int loyaltyPoints;
  final int pointsRedeemed;
  final int visitsCount;
  final double totalSpent;
  final String preferences;
  final String birthday;
  final DateTime? lastVisitAt;
  final DateTime? createdAt;

  double get avgSpend => visitsCount > 0 ? totalSpent / visitsCount : 0;

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'G';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory PosCustomerModel.fromJson(Map<String, dynamic> json) {
    return PosCustomerModel(
      id: (json['id'] ?? '').toString(),
      fullName: (json['full_name'] ?? 'Guest').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      tier: (json['tier'] ?? 'New').toString(),
      loyaltyPoints: (json['loyalty_points'] as num?)?.toInt() ?? 0,
      pointsRedeemed: (json['points_redeemed'] as num?)?.toInt() ?? 0,
      visitsCount: (json['visits_count'] as num?)?.toInt() ?? 0,
      totalSpent: (json['total_spent'] as num?)?.toDouble() ?? 0.0,
      preferences: (json['preferences'] ?? '').toString(),
      birthday: (json['birthday'] ?? '').toString(),
      lastVisitAt: json['last_visit_at'] != null
          ? DateTime.tryParse(json['last_visit_at'].toString())?.toLocal()
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'tier': tier,
        'loyalty_points': loyaltyPoints,
        'points_redeemed': pointsRedeemed,
        'visits_count': visitsCount,
        'total_spent': totalSpent,
        'preferences': preferences.trim(),
        'birthday': birthday.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  PosCustomerModel copyWith({
    String? fullName,
    String? phone,
    String? email,
    String? tier,
    int? loyaltyPoints,
    int? pointsRedeemed,
    int? visitsCount,
    double? totalSpent,
    String? preferences,
    String? birthday,
  }) =>
      PosCustomerModel(
        id: id,
        fullName: fullName ?? this.fullName,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        tier: tier ?? this.tier,
        loyaltyPoints: loyaltyPoints ?? this.loyaltyPoints,
        pointsRedeemed: pointsRedeemed ?? this.pointsRedeemed,
        visitsCount: visitsCount ?? this.visitsCount,
        totalSpent: totalSpent ?? this.totalSpent,
        preferences: preferences ?? this.preferences,
        birthday: birthday ?? this.birthday,
        lastVisitAt: lastVisitAt,
        createdAt: createdAt,
      );
}

class PosSettingsModel {
  const PosSettingsModel({
    this.branchName = 'Gurunanak Colony Flagship',
    this.isOpenForService = true,
    this.websiteUrl = 'https://vamsi068.github.io/Sri_Tabemashou_Pos/',
    this.timezone = 'Asia/Kolkata (GMT+5:30)',
    this.logoUrl = '',
    this.gstRegistrationNo = '',
    this.receiptHeader = 'いらっしゃいませ! Thank you for dining with us.',
    this.receiptPaperSize = '80mm',
    this.printCopies = 1,
    this.openingHoursWeekday = '11:00 AM – 10:30 PM',
    this.openingHoursWeekend = '11:00 AM – 11:30 PM',
    this.kitchenLastOrder = '10:00 PM',
    this.openOnHolidays = true,
    this.enableGst = true,
    this.gstRate = 5.0,
    this.enableServiceCharge = true,
    this.serviceChargeRate = 5.0,
    this.enablePackagingFee = false,
    this.takeawayPackagingFee = 20.0,
    this.pricesIncludeTax = false,
    this.acceptCards = true,
    this.acceptUpiQr = true,
    this.acceptBankTransfer = false,
    this.acceptCash = true,
    this.autoPrintReceipt = true,
    this.soundOnNewOrder = true,
    this.compactMode = false,
    this.darkKdsMode = false,
    this.staffSecurityMode = 'wifi_or_gps',
    this.allowedWifiIps = const [],
    this.restaurantWifiLabel = 'Sri Tabemashou Wi-Fi',
    this.restaurantLat = 16.5062,
    this.restaurantLng = 80.6480,
    this.allowedRadiusMeters = 150,
  });

  final String branchName;
  final bool isOpenForService;
  final String websiteUrl;
  final String timezone;
  final String logoUrl;
  final String gstRegistrationNo;
  final String receiptHeader;
  final String receiptPaperSize;
  final int printCopies;
  final String openingHoursWeekday;
  final String openingHoursWeekend;
  final String kitchenLastOrder;
  final bool openOnHolidays;
  final bool enableGst;
  final double gstRate;
  final bool enableServiceCharge;
  final double serviceChargeRate;
  final bool enablePackagingFee;
  final double takeawayPackagingFee;
  final bool pricesIncludeTax;
  final bool acceptCards;
  final bool acceptUpiQr;
  final bool acceptBankTransfer;
  final bool acceptCash;
  final bool autoPrintReceipt;
  final bool soundOnNewOrder;
  final bool compactMode;
  final bool darkKdsMode;
  final String staffSecurityMode;
  final List<String> allowedWifiIps;
  final String restaurantWifiLabel;
  final double restaurantLat;
  final double restaurantLng;
  final int allowedRadiusMeters;

  factory PosSettingsModel.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PosSettingsModel();
    final rawIps = json['allowed_wifi_ips'];
    final parsedIps = rawIps is List
        ? rawIps.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    return PosSettingsModel(
      branchName: (json['branch_name'] ?? 'Gurunanak Colony Flagship').toString(),
      isOpenForService: (json['is_open_for_service'] as bool?) ?? true,
      websiteUrl: (json['website_url'] ??
              'https://vamsi068.github.io/Sri_Tabemashou_Pos/')
          .toString(),
      timezone: (json['timezone'] ?? 'Asia/Kolkata (GMT+5:30)').toString(),
      logoUrl: (json['logo_url'] ?? '').toString().trim(),
      gstRegistrationNo: (json['gst_registration_no'] ?? '').toString(),
      receiptHeader: (json['receipt_header'] ??
              'いらっしゃいませ! Thank you for dining with us.')
          .toString(),
      receiptPaperSize: (json['receipt_paper_size'] ?? '80mm').toString(),
      printCopies: ((json['print_copies'] as num?)?.toInt() ?? 1).clamp(1, 5),
      openingHoursWeekday:
          (json['opening_hours_weekday'] ?? '11:00 AM – 10:30 PM').toString(),
      openingHoursWeekend:
          (json['opening_hours_weekend'] ?? '11:00 AM – 11:30 PM').toString(),
      kitchenLastOrder:
          (json['kitchen_last_order'] ?? '10:00 PM').toString(),
      openOnHolidays: (json['open_on_holidays'] as bool?) ?? true,
      enableGst: (json['enable_gst'] as bool?) ?? true,
      gstRate: (json['gst_rate'] as num?)?.toDouble() ?? 5.0,
      enableServiceCharge: (json['enable_service_charge'] as bool?) ?? true,
      serviceChargeRate: (json['service_charge_rate'] as num?)?.toDouble() ?? 5.0,
      enablePackagingFee: (json['enable_packaging_fee'] as bool?) ?? false,
      takeawayPackagingFee:
          (json['takeaway_packaging_fee'] as num?)?.toDouble() ?? 20.0,
      pricesIncludeTax: (json['prices_include_tax'] as bool?) ?? false,
      acceptCards: (json['accept_cards'] as bool?) ?? true,
      acceptUpiQr: (json['accept_upi_qr'] as bool?) ?? true,
      acceptBankTransfer: (json['accept_bank_transfer'] as bool?) ?? false,
      acceptCash: (json['accept_cash'] as bool?) ?? true,
      autoPrintReceipt: (json['auto_print_receipt'] as bool?) ?? true,
      soundOnNewOrder: (json['sound_on_new_order'] as bool?) ?? true,
      compactMode: (json['compact_mode'] as bool?) ?? false,
      darkKdsMode: (json['dark_kds_mode'] as bool?) ?? false,
      staffSecurityMode: (json['staff_security_mode'] ?? 'wifi_or_gps').toString(),
      allowedWifiIps: parsedIps,
      restaurantWifiLabel:
          (json['restaurant_wifi_label'] ?? 'Sri Tabemashou Wi-Fi').toString(),
      restaurantLat: (json['restaurant_lat'] as num?)?.toDouble() ?? 16.5062,
      restaurantLng: (json['restaurant_lng'] as num?)?.toDouble() ?? 80.6480,
      allowedRadiusMeters:
          ((json['allowed_radius_meters'] as num?)?.toInt() ?? 150).clamp(25, 5000),
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': 'default',
        'branch_name': branchName,
        'is_open_for_service': isOpenForService,
        'website_url': websiteUrl.trim(),
        'timezone': timezone.trim(),
        'logo_url': logoUrl.trim(),
        'gst_registration_no': gstRegistrationNo.trim(),
        'receipt_header': receiptHeader.trim(),
        'receipt_paper_size': receiptPaperSize,
        'print_copies': printCopies.clamp(1, 5),
        'opening_hours_weekday': openingHoursWeekday.trim(),
        'opening_hours_weekend': openingHoursWeekend.trim(),
        'kitchen_last_order': kitchenLastOrder.trim(),
        'open_on_holidays': openOnHolidays,
        'enable_gst': enableGst,
        'gst_rate': gstRate,
        'enable_service_charge': enableServiceCharge,
        'service_charge_rate': serviceChargeRate,
        'enable_packaging_fee': enablePackagingFee,
        'takeaway_packaging_fee': takeawayPackagingFee,
        'prices_include_tax': pricesIncludeTax,
        'accept_cards': acceptCards,
        'accept_upi_qr': acceptUpiQr,
        'accept_bank_transfer': acceptBankTransfer,
        'accept_cash': acceptCash,
        'auto_print_receipt': autoPrintReceipt,
        'sound_on_new_order': soundOnNewOrder,
        'compact_mode': compactMode,
        'dark_kds_mode': darkKdsMode,
        'staff_security_mode': staffSecurityMode,
        'allowed_wifi_ips': allowedWifiIps,
        'restaurant_wifi_label': restaurantWifiLabel.trim().isEmpty
            ? 'Sri Tabemashou Wi-Fi'
            : restaurantWifiLabel.trim(),
        'restaurant_lat': restaurantLat,
        'restaurant_lng': restaurantLng,
        'allowed_radius_meters': allowedRadiusMeters.clamp(25, 5000),
      };

  PosSettingsModel copyWith({
    String? branchName,
    bool? isOpenForService,
    String? websiteUrl,
    String? timezone,
    String? logoUrl,
    String? gstRegistrationNo,
    String? receiptHeader,
    String? receiptPaperSize,
    int? printCopies,
    String? openingHoursWeekday,
    String? openingHoursWeekend,
    String? kitchenLastOrder,
    bool? openOnHolidays,
    bool? enableGst,
    double? gstRate,
    bool? enableServiceCharge,
    double? serviceChargeRate,
    bool? enablePackagingFee,
    double? takeawayPackagingFee,
    bool? pricesIncludeTax,
    bool? acceptCards,
    bool? acceptUpiQr,
    bool? acceptBankTransfer,
    bool? acceptCash,
    bool? autoPrintReceipt,
    bool? soundOnNewOrder,
    bool? compactMode,
    bool? darkKdsMode,
    String? staffSecurityMode,
    List<String>? allowedWifiIps,
    String? restaurantWifiLabel,
    double? restaurantLat,
    double? restaurantLng,
    int? allowedRadiusMeters,
  }) {
    return PosSettingsModel(
      branchName: branchName ?? this.branchName,
      isOpenForService: isOpenForService ?? this.isOpenForService,
      websiteUrl: websiteUrl ?? this.websiteUrl,
      timezone: timezone ?? this.timezone,
      logoUrl: logoUrl ?? this.logoUrl,
      gstRegistrationNo: gstRegistrationNo ?? this.gstRegistrationNo,
      receiptHeader: receiptHeader ?? this.receiptHeader,
      receiptPaperSize: receiptPaperSize ?? this.receiptPaperSize,
      printCopies: printCopies ?? this.printCopies,
      openingHoursWeekday: openingHoursWeekday ?? this.openingHoursWeekday,
      openingHoursWeekend: openingHoursWeekend ?? this.openingHoursWeekend,
      kitchenLastOrder: kitchenLastOrder ?? this.kitchenLastOrder,
      openOnHolidays: openOnHolidays ?? this.openOnHolidays,
      enableGst: enableGst ?? this.enableGst,
      gstRate: gstRate ?? this.gstRate,
      enableServiceCharge: enableServiceCharge ?? this.enableServiceCharge,
      serviceChargeRate: serviceChargeRate ?? this.serviceChargeRate,
      enablePackagingFee: enablePackagingFee ?? this.enablePackagingFee,
      takeawayPackagingFee: takeawayPackagingFee ?? this.takeawayPackagingFee,
      pricesIncludeTax: pricesIncludeTax ?? this.pricesIncludeTax,
      acceptCards: acceptCards ?? this.acceptCards,
      acceptUpiQr: acceptUpiQr ?? this.acceptUpiQr,
      acceptBankTransfer: acceptBankTransfer ?? this.acceptBankTransfer,
      acceptCash: acceptCash ?? this.acceptCash,
      autoPrintReceipt: autoPrintReceipt ?? this.autoPrintReceipt,
      soundOnNewOrder: soundOnNewOrder ?? this.soundOnNewOrder,
      compactMode: compactMode ?? this.compactMode,
      darkKdsMode: darkKdsMode ?? this.darkKdsMode,
      staffSecurityMode: staffSecurityMode ?? this.staffSecurityMode,
      allowedWifiIps: allowedWifiIps ?? this.allowedWifiIps,
      restaurantWifiLabel: restaurantWifiLabel ?? this.restaurantWifiLabel,
      restaurantLat: restaurantLat ?? this.restaurantLat,
      restaurantLng: restaurantLng ?? this.restaurantLng,
      allowedRadiusMeters: allowedRadiusMeters ?? this.allowedRadiusMeters,
    );
  }
}

class BillingLine {
  const BillingLine({required this.item, required this.qty});
  final PosMenuItem item;
  final int qty;

  double get lineTotal => item.price * qty;
  BillingLine copyWith({int? qty}) => BillingLine(item: item, qty: qty ?? this.qty);
}

class PosUndoBackupMeta {
  const PosUndoBackupMeta({
    required this.recordCount,
    this.createdAt,
  });

  final int recordCount;
  final DateTime? createdAt;
}

class PosStaffAttendanceRecord {
  const PosStaffAttendanceRecord({
    required this.id,
    required this.staffUserId,
    required this.attendanceDate,
    required this.checkInLabel,
    required this.status,
    required this.shiftName,
  });

  final String id;
  final String staffUserId;
  final String attendanceDate;
  final String checkInLabel;
  final String status; // 'On time' | 'Late' | 'Absent' | 'Upcoming'
  final String shiftName;

  factory PosStaffAttendanceRecord.fromJson(Map<String, dynamic> json) {
    return PosStaffAttendanceRecord(
      id: (json['id'] ?? '').toString(),
      staffUserId: (json['staff_user_id'] ?? '').toString(),
      attendanceDate: (json['attendance_date'] ?? '').toString(),
      checkInLabel: (json['check_in_label'] ?? '').toString(),
      status: (json['status'] ?? 'On time').toString(),
      shiftName: (json['shift_name'] ?? 'Shift A').toString(),
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'staff_user_id': staffUserId,
        'attendance_date': attendanceDate,
        'check_in_label': checkInLabel,
        'status': status,
        'shift_name': shiftName,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
}

class PosStaffPayrollRecord {
  const PosStaffPayrollRecord({
    required this.id,
    required this.staffUserId,
    required this.monthKey,
    required this.baseSalary,
    required this.advanceAmount,
    required this.status,
  });

  final String id;
  final String staffUserId;
  final String monthKey;
  final double baseSalary;
  final double advanceAmount;
  final String status; // 'Paid' | 'Processing' | 'Pending'

  factory PosStaffPayrollRecord.fromJson(Map<String, dynamic> json) {
    return PosStaffPayrollRecord(
      id: (json['id'] ?? '').toString(),
      staffUserId: (json['staff_user_id'] ?? '').toString(),
      monthKey: (json['month_key'] ?? '').toString(),
      baseSalary: (json['base_salary'] as num?)?.toDouble() ?? 0.0,
      advanceAmount: (json['advance_amount'] as num?)?.toDouble() ?? 0.0,
      status: (json['status'] ?? 'Pending').toString(),
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'staff_user_id': staffUserId,
        'month_key': monthKey,
        'base_salary': baseSalary,
        'advance_amount': advanceAmount,
        'status': status,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
}

class PosStaffLeaveRequest {
  const PosStaffLeaveRequest({
    required this.id,
    required this.staffUserId,
    required this.staffName,
    required this.staffRole,
    required this.dateRangeLabel,
    required this.reason,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String staffUserId;
  final String staffName;
  final String staffRole;
  final String dateRangeLabel;
  final String reason;
  final String status; // 'Pending' | 'Approved' | 'Rejected'
  final DateTime? createdAt;

  factory PosStaffLeaveRequest.fromJson(Map<String, dynamic> json) {
    return PosStaffLeaveRequest(
      id: (json['id'] ?? '').toString(),
      staffUserId: (json['staff_user_id'] ?? '').toString(),
      staffName: (json['staff_name'] ?? 'Staff').toString(),
      staffRole: (json['staff_role'] ?? 'Staff').toString(),
      dateRangeLabel: (json['date_range_label'] ?? '').toString(),
      reason: (json['reason'] ?? '').toString(),
      status: (json['status'] ?? 'Pending').toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
          : null,
    );
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        'staff_user_id': staffUserId,
        'staff_name': staffName,
        'staff_role': staffRole,
        'date_range_label': dateRangeLabel,
        'reason': reason,
        'status': status,
      };
}
