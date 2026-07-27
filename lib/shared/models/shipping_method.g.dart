// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shipping_method.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ShippingMethod _$ShippingMethodFromJson(Map<String, dynamic> json) =>
    _ShippingMethod(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      price: json['price'] as num? ?? 0,
      minDays: (json['min_days'] as num?)?.toInt() ?? 1,
      maxDays: (json['max_days'] as num?)?.toInt() ?? 3,
      isActive: json['is_active'] as bool? ?? true,
    );

Map<String, dynamic> _$ShippingMethodToJson(_ShippingMethod instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'description': instance.description,
      'price': instance.price,
      'min_days': instance.minDays,
      'max_days': instance.maxDays,
      'is_active': instance.isActive,
    };
