import 'package:flutter/material.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/widgets/photo.dart';

/// Names, icons and photos for the category IDs the API uses.
class ServiceCategory {
  const ServiceCategory(
    this.id,
    this.slug,
    this._name,
    this.icon,
    this.photo, [
    this.focus = Alignment.center,
  ]);

  final int id;
  final String slug;
  final String _name;
  final IconData icon;
  final String photo;

  /// Where the work is in [photo], so square crops show the job itself
  /// rather than a wall or a shoulder.
  final Alignment focus;

  String get name => tr(_name);

  /// For full-width headers.
  String get banner => photo;
}

const serviceCategories = [
  ServiceCategory(
    1,
    'plumbing',
    'Plumbing',
    Icons.plumbing_rounded,
    Photos.plumbing,
    Alignment(0.55, 0),
  ),
  ServiceCategory(
    2,
    'electrical',
    'Electrical',
    Icons.electrical_services_rounded,
    Photos.electrical,
    Alignment(0.1, 0),
  ),
  ServiceCategory(
    3,
    'cleaning',
    'Cleaning',
    Icons.cleaning_services_rounded,
    Photos.cleaning,
    Alignment(0.1, 0),
  ),
  ServiceCategory(
    4,
    'carpentry',
    'Carpentry',
    Icons.carpenter_rounded,
    Photos.carpentry,
    Alignment(-0.15, 0),
  ),
  ServiceCategory(
    5,
    'painting',
    'Painting',
    Icons.format_paint_rounded,
    Photos.painting,
    Alignment(-0.4, 0),
  ),
  ServiceCategory(
    6,
    'appliances',
    'Appliances',
    Icons.kitchen_rounded,
    Photos.appliances,
    Alignment(-0.05, 0),
  ),
  ServiceCategory(
    7,
    'computer',
    'Computer & Wi-Fi',
    Icons.laptop_mac_rounded,
    Photos.computer,
    Alignment(0.15, 0),
  ),
  ServiceCategory(
    8,
    'pest-control',
    'Pest Control',
    Icons.pest_control_rounded,
    Photos.pest,
    Alignment(0, 0),
  ),
];

const _other = ServiceCategory(
  0,
  '',
  'Service',
  Icons.home_repair_service_rounded,
  Photos.hero,
);

ServiceCategory categoryOf(int id) => serviceCategories.firstWhere(
  (category) => category.id == id,
  orElse: () => _other,
);
