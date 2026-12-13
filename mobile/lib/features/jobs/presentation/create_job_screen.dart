import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/l10n/tr.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/extensions/money_extensions.dart';
import '../../../core/motion/celebrate.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/photo.dart';
import '../../../core/widgets/schedule_picker.dart';
import '../../../core/widgets/ui.dart';
import '../../catalog/data/catalog_repository.dart';
import '../../catalog/domain/catalog.dart';
import '../data/job_repository.dart';
import '../domain/categories.dart';
import '../providers/job_providers.dart';
import 'location_fields.dart';
import 'problem_photos.dart';
import 'problem_videos.dart';
import 'provider_summary.dart';

class CreateJobScreen extends ConsumerStatefulWidget {
  const CreateJobScreen({
    this.initialCategory,
    this.serviceId,
    this.date,
    this.slot,
    this.repeatJobId,
    this.providerId,
    this.bookNow = false,
    this.media,
    super.key,
  });

  final int? initialCategory;
  final String? serviceId;
  final String? date;
  final String? slot;

  /// An earlier job to copy, so a repeat booking takes a few taps.
  final String? repeatJobId;

  /// A provider to ask directly, such as a favourite.
  final String? providerId;

  /// Start with Book now chosen, for a service with a fixed price.
  final bool bookNow;

  /// Photos and videos taken with the in-app camera before this form.
  final ProblemMedia? media;

  @override
  ConsumerState<CreateJobScreen> createState() => _CreateJobScreenState();
}

class _CreateJobScreenState extends ConsumerState<CreateJobScreen> {
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  final _address = TextEditingController();
  final _location = LocationChoice();
  late int? _category = widget.initialCategory;
  late String? _date = widget.date;
  late String? _slot = widget.slot;
  late String? _serviceId = widget.serviceId;
  late String? _providerId = widget.providerId;
  late bool _bookNow = widget.bookNow;
  late var _photos = <Uint8List>[...?widget.media?.photos];
  late var _videos = <XFile>[...?widget.media?.videos];

  /// What the button says while videos upload after posting.
  String? _uploading;
  var _categoryMissing = false;
  var _locationMissing = false;
  var _busy = false;

  /// The job went through: the button shows a tick for a moment.
  var _done = false;

  @override
  void initState() {
    super.initState();
    if (widget.repeatJobId != null) _copyJob(widget.repeatJobId!);
  }

  Future<void> _copyJob(String id) async {
    try {
      final job = await ref.read(jobRepositoryProvider).job(id);
      if (!mounted) return;
      final place = job.jobLocation;
      if (place != null) _location.choosePrevious(place.lat, place.lng);
      setState(() {
        _category = job.categoryId;
        _serviceId ??= job.serviceId;
        _description.text = job.description;
        _address.text = job.address;
      });
    } catch (error) {
      if (mounted) context.showError(error);
    }
  }

  /// Videos upload after posting, showing progress on the button. A failed
  /// one shouldn't lose the job.
  Future<void> _uploadVideos(String jobId) async {
    final jobs = ref.read(jobRepositoryProvider);
    for (var i = 0; i < _videos.length; i++) {
      void show(double sent) {
        if (!mounted) return;
        setState(
          () => _uploading = tr('Uploading video {0} of {1}... {2}%', [
            '${i + 1}',
            '${_videos.length}',
            '${(sent * 100).round()}',
          ]),
        );
      }

      show(0);
      try {
        await jobs.uploadVideo(
          jobId,
          await _videos[i].readAsBytes(),
          onProgress: show,
        );
      } catch (_) {
        if (mounted) {
          context.showMessage(
            tr(
              "Your job is posted, but a video didn't upload. Add it from the job.",
            ),
          );
        }
        return;
      }
    }
  }

  /// Photos upload after posting. A failed one shouldn't lose the job.
  Future<void> _uploadPhotos(String jobId) async {
    if (_photos.isEmpty) return;
    try {
      final jobs = ref.read(jobRepositoryProvider);
      for (final photo in _photos) {
        await jobs.uploadPhoto(jobId, photo);
      }
    } catch (_) {
      if (mounted) {
        context.showMessage(
          tr(
            "Your job is posted, but a photo didn't upload. Add it from the job.",
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _description.dispose();
    _address.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _submit(CatalogService? service) async {
    final category = service?.categoryId ?? _category;
    final bookNow = _bookNow && (service?.fixedPricePaisa ?? 0) > 0;
    setState(() {
      _categoryMissing = category == null;
      _locationMissing = !_location.hasValue;
    });
    final valid = _form.currentState!.validate();
    if (!valid || category == null || !_location.hasValue) return;

    setState(() => _busy = true);
    try {
      final job = await ref
          .read(jobRepositoryProvider)
          .create(
            categoryId: category,
            serviceId: service?.id,
            description: _description.text.trim(),
            address: _address.text.trim(),
            lat: _location.lat,
            lng: _location.lng,
            preferredDate: _date,
            preferredSlot: _slot,
            preferredProviderId: _providerId,
            bookNow: bookNow,
          );
      await _uploadPhotos(job.id);
      await _uploadVideos(job.id);
      ref.invalidate(myJobsProvider);
      if (!mounted) return;
      setState(() => _done = true);
      if (!Motion.reduced(context)) {
        await Future<void>.delayed(const Duration(milliseconds: 450));
        if (!mounted) return;
      }
      showSuccess(
        context,
        message: bookNow ? tr('Booked') : tr('Job posted'),
        kind: bookNow ? SuccessKind.lock : SuccessKind.tick,
      );
      context.pushReplacement('/jobs/${job.id}');
    } catch (error) {
      if (mounted) {
        context.showError(error);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = _serviceId == null
        ? null
        : ref.watch(catalogProvider).value?.serviceById(_serviceId!);
    final asked = _providerId == null
        ? null
        : ref.watch(providerDetailProvider(_providerId!)).value?.$1;
    final categories = asked == null
        ? serviceCategories
        : serviceCategories.where((c) => asked.categoryIds.contains(c.id));
    final fixedPrice = service?.fixedPricePaisa ?? 0;
    final bookNow = _bookNow && fixedPrice > 0;
    final String action;
    if (_uploading != null) {
      action = _uploading!;
    } else if (_busy) {
      action = bookNow ? tr('Booking...') : tr('Posting...');
    } else {
      action = bookNow
          ? tr('Book now and pay {0}', [fixedPrice.asRupeesShort])
          : tr('Post job and get bids');
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr('Post a job'))),
      bottomNavigationBar: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: BottomActionBar(
            children: [
              FilledButton(
                onPressed: _busy ? null : () => _submit(service),
                child: BusyLabel(action, busy: _busy && !_done, done: _done),
              ),
            ],
          ),
        ),
      ),
      body: Form(
        key: _form,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: FormScroll(
              children: [
                if (asked != null) ...[
                  AppCard(
                    child: Row(
                      children: [
                        const IconTile(icon: Icons.favorite_rounded),
                        const SizedBox(width: AppTheme.gapMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('Asking {0}', [asked.name]),
                                style: context.text.titleSmall,
                              ),
                              RatingLabel(profile: asked),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: tr('Ask anyone nearby instead'),
                          onPressed: () => setState(() => _providerId = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTheme.gapXl),
                ],
                if (service != null) ...[
                  _ChosenService(service: service),
                  if (fixedPrice > 0) ...[
                    const SizedBox(height: AppTheme.gapMd),
                    _PricingChoice(
                      price: fixedPrice,
                      bookNow: bookNow,
                      onChanged: (value) => setState(() => _bookNow = value),
                    ),
                  ],
                ] else ...[
                  SectionTitle(tr('Which service?')),
                  LayoutBuilder(
                    builder: (context, constraints) => GridView.count(
                      crossAxisCount: constraints.maxWidth > 560 ? 4 : 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: AppTheme.gapSm,
                      crossAxisSpacing: AppTheme.gapSm,
                      childAspectRatio: 1.15,
                      children: [
                        for (final category in categories)
                          CategoryOption(
                            category: category,
                            selected: _category == category.id,
                            onTap: () => setState(() {
                              _category = category.id;
                              _categoryMissing = false;
                            }),
                          ),
                      ],
                    ),
                  ),
                  if (_categoryMissing)
                    Padding(
                      padding: const EdgeInsets.only(top: AppTheme.gapSm),
                      child: Text(
                        tr('Choose a service'),
                        style: context.text.bodySmall!.copyWith(
                          color: context.colors.error,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(tr('What needs doing?')),
                TextFormField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: tr(
                      'For example: kitchen tap is leaking under the sink',
                    ),
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? tr('Describe the job so providers can price it')
                      : null,
                ),
                const SizedBox(height: AppTheme.gapLg),
                Text(
                  tr('Add photos and videos (optional)'),
                  style: context.text.titleSmall,
                ),
                const SizedBox(height: AppTheme.gapXs),
                Text(
                  tr(
                    'Providers price more accurately when they can see the '
                    'problem. Avoid showing people or private documents.',
                  ),
                  style: context.text.bodySmall!.copyWith(
                    color: context.palette.muted,
                  ),
                ),
                const SizedBox(height: AppTheme.gapSm),
                ProblemPhotoPicker(
                  photos: _photos,
                  onChanged: (photos) => setState(() => _photos = photos),
                ),
                const SizedBox(height: AppTheme.gapSm),
                ProblemVideoPicker(
                  videos: _videos,
                  onChanged: (videos) => setState(() => _videos = videos),
                ),
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(tr('When?')),
                SchedulePicker(
                  date: _date,
                  slot: _slot,
                  onChanged: (date, slot) => setState(() {
                    _date = date;
                    _slot = slot;
                  }),
                ),
                const SizedBox(height: AppTheme.gapXl),
                SectionTitle(tr('Where?')),
                LocationPicker(
                  choice: _location,
                  missing: _locationMissing && !_location.hasValue,
                ),
                const SizedBox(height: AppTheme.gapSm),
                TextFormField(
                  controller: _address,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: tr('House, street or nearby landmark'),
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? tr('Add the address')
                      : null,
                ),
                const SizedBox(height: AppTheme.gapLg),
                if (bookNow)
                  InfoBanner(
                    title: tr('Paid now, held safely'),
                    message: tr(
                      '{0} leaves your wallet when you book and stays on hold '
                      'until the job is done. If no provider is free, or you '
                      'cancel before one takes it, you get it all back.',
                      [fixedPrice.asRupeesShort],
                    ),
                    tone: Tone.brand,
                    icon: Icons.lock_outline_rounded,
                  )
                else
                  InfoBanner(
                    title: tr('Free to post'),
                    message: tr(
                      "You'll only pay when you accept a bid, and the payment "
                      'stays on hold until the job is done.',
                    ),
                    tone: Tone.brand,
                    icon: Icons.verified_user_outlined,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChosenService extends StatelessWidget {
  const _ChosenService({required this.service});

  final CatalogService service;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          PhotoThumb(
            categoryOf(service.categoryId).photo,
            alignment: categoryOf(service.categoryId).focus,
          ),
          const SizedBox(width: AppTheme.gapMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.displayName, style: context.text.titleSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Book at the fixed price now, or ask for bids as usual.
class _PricingChoice extends StatelessWidget {
  const _PricingChoice({
    required this.price,
    required this.bookNow,
    required this.onChanged,
  });

  final int price;
  final bool bookNow;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option({
      required bool value,
      required IconData icon,
      required String title,
      required String subtitle,
    }) {
      final selected = bookNow == value;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: AppCard(
            onTap: () => onChanged(value),
            selected: selected,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 20, color: context.colors.primary),
                    const Spacer(),
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 20,
                      color: selected
                          ? context.colors.primary
                          : context.palette.muted,
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.gapSm),
                Text(title, style: context.text.titleSmall),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: context.text.bodySmall!.copyWith(
                    color: context.palette.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          option(
            value: true,
            icon: Icons.bolt_rounded,
            title: tr('Book now · {0}', [price.asRupeesShort]),
            subtitle: tr('Fixed price. The first free provider takes it.'),
          ),
          const SizedBox(width: AppTheme.gapSm),
          option(
            value: false,
            icon: Icons.gavel_rounded,
            title: tr('Get bids'),
            subtitle: tr('Compare prices from several providers.'),
          ),
        ],
      ),
    );
  }
}

/// A category to choose, shown as its photo with the name underneath.
/// A category to choose: its photo with the name underneath.
class CategoryOption extends StatelessWidget {
  const CategoryOption({
    required this.category,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final ServiceCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusMd);
    return Semantics(
      selected: selected,
      button: true,
      label: category.name,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: AppPhoto(category.photo, cacheWidth: 400)),
                ColoredBox(
                  color: selected
                      ? context.colors.primary
                      : context.colors.surface,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.gapSm,
                      vertical: 6,
                    ),
                    child: Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium!.copyWith(
                        color: selected
                            ? context.colors.onPrimary
                            : context.colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (selected)
              Positioned(
                top: AppTheme.gapSm,
                right: AppTheme.gapSm,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: context.colors.primary,
                  ),
                ),
              ),
            Material(
              color: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: selected
                    ? BorderSide(color: context.colors.primary, width: 3)
                    : BorderSide.none,
              ),
              child: InkWell(onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}
