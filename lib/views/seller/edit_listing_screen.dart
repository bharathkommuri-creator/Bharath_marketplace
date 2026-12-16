import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../services/image_processing_service.dart';
import '../../services/location_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import 'widgets/char_counter_pill.dart';
import 'widgets/deposit_recovery_indicator.dart';
import 'widgets/map_url_input_field.dart';

class EditListingScreen extends StatefulWidget {
  final ResaleListing listing;

  const EditListingScreen({super.key, required this.listing});

  @override
  State<EditListingScreen> createState() => _EditListingScreenState();
}

class _EditListingScreenState extends State<EditListingScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _providerController;
  late final TextEditingController _providerPhoneController;
  late final TextEditingController _locationController;
  late final TextEditingController _originalPriceController;
  late final TextEditingController _depositPaidController;
  late final TextEditingController _resalePriceController;
  late final TextEditingController _reasonController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _mapUrlController;

  late String _selectedCategory;
  late DateTime _eventDate;
  final List<_EditablePhotoSlot> _photoSlots = [];
  final List<String> _removedExistingUrls = [];
  int _calculatedDiscount = 0;
  bool _isSaving = false;
  String _saveProgressText = '';

  final List<String> _categoryOptions = const [
    'Hotels',
    'Venues',
    'Photography',
    'Catering',
    'Gyms',
    'Events',
    'Others',
  ];

  @override
  void initState() {
    super.initState();
    final b = widget.listing.booking;
    _titleController = TextEditingController(text: b.title);
    _providerController = TextEditingController(text: b.providerName);
    _providerPhoneController = TextEditingController(text: b.providerPhone);
    _locationController = TextEditingController(text: b.location);
    _originalPriceController = TextEditingController(text: b.originalPrice.toStringAsFixed(0));
    _depositPaidController = TextEditingController(text: b.depositPaid.toStringAsFixed(0));
    _resalePriceController = TextEditingController(text: widget.listing.resalePrice.toStringAsFixed(0));
    _reasonController = TextEditingController(text: widget.listing.cancellationReason);
    _descriptionController = TextEditingController(text: b.description);
    _mapUrlController = TextEditingController(text: b.mapUrl);

    _selectedCategory = _categoryOptions.contains(b.category) ? b.category : 'Hotels';
    _eventDate = b.eventDate.isAfter(DateTime.now())
        ? b.eventDate
        : DateTime.now().add(const Duration(days: 7));

    // Seed up to 5 existing photos (skip stock Unsplash fallback when no user photos exist)
    final isDefaultStockOnly = b.imageUrls.isEmpty &&
        b.imageUrl.contains('images.unsplash.com/photo-1566073771259-6a8506099945');
    if (!isDefaultStockOnly) {
      for (final url in b.galleryImages.take(ImageProcessingService.maxPhotosPerListing)) {
        if (url.trim().isNotEmpty) {
          _photoSlots.add(_EditablePhotoSlot.existing(url.trim()));
        }
      }
    }
    _recalculateDiscount();
    _originalPriceController.addListener(_onPricingChanged);
    _depositPaidController.addListener(_onPricingChanged);
    _resalePriceController.addListener(_onPricingChanged);
  }

  void _onPricingChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _originalPriceController.removeListener(_onPricingChanged);
    _depositPaidController.removeListener(_onPricingChanged);
    _resalePriceController.removeListener(_onPricingChanged);
    _titleController.dispose();
    _providerController.dispose();
    _providerPhoneController.dispose();
    _locationController.dispose();
    _originalPriceController.dispose();
    _depositPaidController.dispose();
    _resalePriceController.dispose();
    _reasonController.dispose();
    _descriptionController.dispose();
    _mapUrlController.dispose();
    super.dispose();
  }

  void _recalculateDiscount() {
    final orig = double.tryParse(_originalPriceController.text.trim()) ?? 0;
    final res = double.tryParse(_resalePriceController.text.trim()) ?? 0;
    if (orig > 0 && res > 0 && res < orig) {
      setState(() {
        _calculatedDiscount = (((orig - res) / orig) * 100).round();
      });
    } else {
      setState(() {
        _calculatedDiscount = 0;
      });
    }
  }

  Future<void> _pickAdditionalPhotos() async {
    final remaining =
        ImageProcessingService.maxPhotosPerListing - _photoSlots.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can attach up to 5 photos per listing.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final picker = ImagePicker();
    if (kIsWeb || MediaQuery.of(context).size.width >= 600) {
      final files = await picker.pickMultiImage();
      await _appendPickedEditFiles(files, remaining);
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Add Listing Photos (${_photoSlots.length}/5)',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF15803D)),
              title: Text('Choose from Gallery (up to $remaining)'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF15803D)),
              title: const Text('Take Photo with Camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    if (source == ImageSource.gallery) {
      final files = await picker.pickMultiImage();
      await _appendPickedEditFiles(files, remaining);
    } else {
      final shot = await picker.pickImage(source: ImageSource.camera);
      if (shot != null) {
        await _appendPickedEditFiles([shot], remaining);
      }
    }
  }

  Future<void> _appendPickedEditFiles(List<XFile> files, int remaining) async {
    if (files.isEmpty) return;

    final added = <_EditablePhotoSlot>[];
    int oversizedCount = 0;
    final capped = files.length > remaining;

    for (final file in files.take(remaining)) {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) continue;
      if (bytes.lengthInBytes > ImageProcessingService.maxRawFileSizeBytes) {
        oversizedCount++;
        continue;
      }
      added.add(_EditablePhotoSlot.local(bytes));
    }

    if (!mounted) return;
    if (added.isNotEmpty) {
      setState(() => _photoSlots.addAll(added));
    }

    if (oversizedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$oversizedCount photo(s) exceeded the 10 MB raw file limit and were skipped.',
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (capped) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maximum 5 photos per listing reached.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _setAsCover(int index) {
    if (index <= 0 || index >= _photoSlots.length) return;
    setState(() {
      final selected = _photoSlots.removeAt(index);
      _photoSlots.insert(0, selected);
    });
  }

  void _removePhotoAt(int index) {
    if (index < 0 || index >= _photoSlots.length) return;
    final removed = _photoSlots[index];
    setState(() {
      _photoSlots.removeAt(index);
      if (removed.existingUrl != null &&
          StorageService.isManagedListingImageUrl(removed.existingUrl!)) {
        _removedExistingUrls.add(removed.existingUrl!);
      }
    });
  }

  void _swapPhotoSlots(int fromIndex, int toIndex) {
    if (fromIndex < 0 ||
        fromIndex >= _photoSlots.length ||
        toIndex < 0 ||
        toIndex >= _photoSlots.length) {
      return;
    }
    setState(() {
      final temp = _photoSlots[fromIndex];
      _photoSlots[fromIndex] = _photoSlots[toIndex];
      _photoSlots[toIndex] = temp;
    });
  }

  @override
  Widget build(BuildContext context) {
    final marketplace = context.read<MarketplaceProvider>();
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Edit My Resale Ad',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.textDark),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.lightMintBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.edit_note_rounded, size: 16, color: AppTheme.primaryGreen),
                SizedBox(width: 4),
                Text(
                  'Editing Mode',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryGreen),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 24.0 : 16.0,
            vertical: isDesktop ? 32.0 : 16.0,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Container(
              padding: EdgeInsets.all(isDesktop ? 32.0 : 20.0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.borderLight),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.edit_calendar_rounded, color: Color(0xFF2563EB), size: 24),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Make Additional Changes',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.darkForest,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Update price, date, host details, description, or location for your ad.',
                                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Section 1: Basic Listing Information
                    _buildSectionCard(
                      icon: Icons.bookmark_added_rounded,
                      title: '1. Basic Listing Information',
                      subtitle: 'Select the category and set a descriptive title for your deal.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: _buildCategoryDropdown()),
                                const SizedBox(width: 16),
                                Expanded(flex: 5, child: _buildTitleField()),
                              ],
                            )
                          else ...[
                            _buildCategoryDropdown(),
                            const SizedBox(height: 16),
                            _buildTitleField(),
                          ],
                          const SizedBox(height: 16),
                          _buildDatePicker(context),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Section 2: Service Provider / Host Details (Mandatory)
                    _buildSectionCard(
                      icon: Icons.business_rounded,
                      title: '2. Service Provider & Host Details',
                      subtitle: 'Mandatory details required for buyers to verify the reservation directly with the host.',
                      isHighlighted: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildProviderField()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildProviderPhoneField()),
                              ],
                            )
                          else ...[
                            _buildProviderField(),
                            const SizedBox(height: 16),
                            _buildProviderPhoneField(),
                          ],
                          const SizedBox(height: 16),
                          _buildLocationField(),
                          const SizedBox(height: 16),
                          _buildMapUrlField(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Section 3: Pricing & Deposit
                    _buildSectionCard(
                      icon: Icons.payments_rounded,
                      title: '3. Pricing & Savings',
                      subtitle: 'State your original booking cost and your discounted asking price.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildOriginalPriceField()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildDepositField()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildResalePriceField()),
                              ],
                            )
                          else ...[
                            _buildOriginalPriceField(),
                            const SizedBox(height: 16),
                            _buildDepositField(),
                            const SizedBox(height: 16),
                            _buildResalePriceField(),
                          ],
                          const SizedBox(height: 14),
                          DepositRecoveryIndicator(
                            originalPrice: double.tryParse(
                                    _originalPriceController.text.trim()) ??
                                0,
                            depositPaid: double.tryParse(
                                    _depositPaidController.text.trim()) ??
                                0,
                            resalePrice: double.tryParse(
                                    _resalePriceController.text.trim()) ??
                                0,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Description Tab / Field
                    _buildDescriptionField(),
                    const SizedBox(height: 16),

                    // Cancellation Reason
                    _buildReasonField(),
                    const SizedBox(height: 20),

                    // Listing Photo Section
                    _buildPhotoSection(),
                    const SizedBox(height: 28),

                    // Update Ad CTA Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        icon: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.check_circle_outline_rounded, size: 20),
                        label: Text(
                          _isSaving
                              ? (_saveProgressText.isNotEmpty
                                  ? _saveProgressText
                                  : 'Saving Changes...')
                              : 'Save & Update Ad',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryGreen,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 2,
                        ),
                        onPressed: _isSaving
                            ? null
                            : () async {
                                if (_formKey.currentState!.validate()) {
                                  final newlyUploadedUrls = <String>[];
                                  try {
                                    final totalNew = _photoSlots
                                        .where((s) => s.localBytes != null)
                                        .length;
                                    setState(() {
                                      _isSaving = true;
                                      _saveProgressText = totalNew > 0
                                          ? 'Optimizing & uploading 1/$totalNew...'
                                          : 'Saving Changes...';
                                    });
                                    final auth = Provider.of<AuthProvider>(context, listen: false);
                                    final seller = auth.currentProfile;
                                    if (seller == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Please log in first.')),
                                      );
                                      return;
                                    }

                                    // Build ordered gallery URLs (keep existing + watermark/upload new)
                                    final finalImageUrls = <String>[];
                                    int uploadedIdx = 0;
                                    for (final slot in _photoSlots) {
                                      if (slot.existingUrl != null) {
                                        finalImageUrls.add(slot.existingUrl!);
                                      } else if (slot.localBytes != null) {
                                        uploadedIdx++;
                                        if (mounted) {
                                          setState(() {
                                            _saveProgressText =
                                                'Optimizing & uploading $uploadedIdx/$totalNew...';
                                          });
                                        }
                                        final watermarked =
                                            await ImageProcessingService.processAndWatermark(
                                          slot.localBytes!,
                                        );
                                        final url =
                                            await StorageService.uploadListingImageBytes(
                                          bytes: watermarked,
                                          extension: 'jpg',
                                          userId: seller.id,
                                        );
                                        newlyUploadedUrls.add(url);
                                        finalImageUrls.add(url);
                                      }
                                    }

                                    if (mounted) {
                                      setState(() => _saveProgressText = 'Updating Ad...');
                                    }

                                    await marketplace.updateListing(
                                      listingId: widget.listing.id,
                                      sellerId: seller.id,
                                      title: _titleController.text.trim(),
                                      category: _selectedCategory,
                                      providerName: _providerController.text.trim(),
                                      location: _locationController.text.trim(),
                                      originalPrice: double.parse(_originalPriceController.text.trim()),
                                      depositPaid: double.parse(_depositPaidController.text.trim()),
                                      resalePrice: double.parse(_resalePriceController.text.trim()),
                                      eventDate: _eventDate,
                                      cancellationReason: _reasonController.text.trim(),
                                      providerPhone: _providerPhoneController.text.trim(),
                                      description: _descriptionController.text.trim(),
                                      imageUrl: finalImageUrls.isNotEmpty ? finalImageUrls.first : '',
                                      imageUrls: finalImageUrls,
                                      mapUrl: _mapUrlController.text.trim(),
                                    );

                                    // Delete any removed existing storage files ONLY after DB update succeeds
                                    if (_removedExistingUrls.isNotEmpty) {
                                      await StorageService.deleteListingImages(_removedExistingUrls);
                                    }

                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('✓ Ad updated successfully!'),
                                        backgroundColor: AppTheme.primaryGreen,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                    Navigator.pop(context, true);
                                  } catch (e) {
                                    if (newlyUploadedUrls.isNotEmpty) {
                                      await StorageService.deleteListingImages(newlyUploadedUrls);
                                    }
                                    if (!context.mounted) return;
                                    final msg = e.toString().replaceFirst('Exception: ', '');
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Failed to update ad: $msg'),
                                        backgroundColor: Colors.red.shade700,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(() {
                                        _isSaving = false;
                                        _saveProgressText = '';
                                      });
                                    }
                                  }
                                }
                              },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- Sub-widgets for Form Fields ---

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
    bool isHighlighted = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isHighlighted ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlighted ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0),
          width: isHighlighted ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: isHighlighted ? AppTheme.primaryGreen : AppTheme.lightMintBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: isHighlighted ? Colors.white : AppTheme.primaryGreen,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: isHighlighted ? const Color(0xFF14532D) : AppTheme.darkForest,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isHighlighted ? const Color(0xFF166534) : AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Category', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: _selectedCategory,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.category_outlined, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          items: _categoryOptions.map((cat) => DropdownMenuItem(value: cat, child: Text(cat, style: const TextStyle(fontSize: 13.5)))).toList(),
          onChanged: (val) {
            if (val != null) setState(() => _selectedCategory = val);
          },
        ),
      ],
    );
  }

  Widget _buildTitleField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Listing Title', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _titleController,
          decoration: InputDecoration(
            hintText: 'e.g. 2 Nights Deluxe Sea-Facing Room',
            prefixIcon: const Icon(Icons.title_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: ListingFieldValidators.validateTitle,
        ),
        CharCounterPill(
          controller: _titleController,
          minLength: ListingFieldValidators.titleMinLength,
          maxLength: ListingFieldValidators.titleMaxLength,
        ),
      ],
    );
  }

  Widget _buildProviderField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: const TextSpan(
            text: 'Property / Service Name ',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
            children: [
              TextSpan(text: '*', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _providerController,
          decoration: InputDecoration(
            hintText: 'e.g. Taj Hotel & Resort / Grand Palace Banquets',
            prefixIcon: const Icon(Icons.business_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: (v) => v == null || v.trim().isEmpty ? 'Property / Service name is required' : null,
        ),
      ],
    );
  }

  Widget _buildProviderPhoneField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: const TextSpan(
            text: 'Host / Provider Contact Phone ',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
            children: [
              TextSpan(text: '*', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _providerPhoneController,
          keyboardType: TextInputType.phone,
          maxLength: 20,
          decoration: InputDecoration(
            hintText: 'e.g. +91 98765 43210 (Front desk / Helpline)',
            prefixIcon: const Icon(Icons.phone_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            counterText: '',
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Host / Provider phone number is required';
            }
            final cleaned = v.trim().replaceAll(RegExp(r'[\s\-\(\)\+]'), '');
            if (!RegExp(r'^\d{7,15}$').hasMatch(cleaned)) {
              return 'Enter a valid phone number (7–15 digits)';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildLocationField() {
    final popularCities = [
      'Hyderabad, Telangana', 'Bangalore, Karnataka', 'Mumbai, Maharashtra',
      'Delhi NCR', 'Goa', 'Chennai, Tamil Nadu', 'Pune, Maharashtra',
      'Jaipur, Rajasthan', 'Kolkata, West Bengal', 'Ahmedabad, Gujarat',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.location_on_rounded, color: AppTheme.primaryGreen, size: 16),
                SizedBox(width: 6),
                Text('Location (City / State / Area)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
              ],
            ),
            InkWell(
              onTap: () async {
                final loc = await LocationService.detectUserLocation();
                setState(() => _locationController.text = loc.cityState);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('✓ Detected: ${loc.cityState}'),
                      backgroundColor: AppTheme.primaryGreen,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.my_location_rounded, size: 12, color: Color(0xFF2563EB)),
                    SizedBox(width: 4),
                    Text(
                      'Use Current Location',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // City Quick-Pick Chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: popularCities.map((city) {
            final isSelected = _locationController.text.trim() == city ||
                _locationController.text.trim().startsWith(city.split(',').first);
            return InkWell(
              onTap: () => setState(() => _locationController.text = city),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected ? AppTheme.primaryGreen : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? AppTheme.primaryGreen : AppTheme.borderLight,
                    width: 1.3,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_city_rounded,
                      size: 12,
                      color: isSelected ? Colors.white : AppTheme.textMuted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      city,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : AppTheme.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 10),

        // Manual location text input
        TextFormField(
          controller: _locationController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'e.g. Banjara Hills, Hyderabad or Candolim, Goa',
            prefixIcon: const Icon(Icons.edit_location_alt_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: (v) => v == null || v.trim().isEmpty ? 'Location is required' : null,
        ),
      ],
    );
  }

  Widget _buildMapUrlField() {
    return MapUrlInputField(controller: _mapUrlController);
  }

  Widget _buildDatePicker(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Event / Reservation Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _eventDate,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (picked != null) setState(() => _eventDate = picked);
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, color: AppTheme.primaryGreen, size: 18),
                const SizedBox(width: 10),
                Text(
                  DateFormat('dd MMM yyyy (EEEE)').format(_eventDate),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textDark),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDepositField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Deposit Paid (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _depositPaidController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.currency_rupee_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Required';
            final dep = double.tryParse(v);
            if (dep == null || dep < 0) return 'Must be >= 0';
            final orig = double.tryParse(_originalPriceController.text) ?? 0;
            if (orig > 0 && dep > orig) return 'Cannot exceed total price';
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildOriginalPriceField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Original Total Price (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _originalPriceController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.receipt_long_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onChanged: (_) => _recalculateDiscount(),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Required';
            final orig = double.tryParse(v);
            if (orig == null || orig <= 0) return 'Must be > 0';
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildResalePriceField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Resale Asking Price (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _resalePriceController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.price_check_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onChanged: (_) => _recalculateDiscount(),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Required';
            final res = double.tryParse(v);
            if (res == null || res <= 0) return 'Must be > 0';
            final orig = double.tryParse(_originalPriceController.text) ?? 0;
            if (orig > 0 && res >= orig) {
              return 'Must be less than original price';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildDescriptionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Description', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _descriptionController,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'e.g. Deluxe Room including buffet breakfast, pool access, free WiFi...',
            prefixIcon: const Padding(
              padding: EdgeInsets.only(bottom: 40),
              child: Icon(Icons.description_rounded, color: AppTheme.primaryGreen, size: 20),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: ListingFieldValidators.validateDescription,
        ),
        CharCounterPill(
          controller: _descriptionController,
          maxLength: ListingFieldValidators.descriptionMaxLength,
        ),
      ],
    );
  }

  Widget _buildReasonField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Reason for Reselling', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _reasonController,
          maxLines: 2,
          decoration: InputDecoration(
            hintText: 'e.g. Travel dates rescheduled due to business meeting',
            prefixIcon: const Icon(Icons.help_outline_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: ListingFieldValidators.validateReason,
        ),
        CharCounterPill(
          controller: _reasonController,
          minLength: ListingFieldValidators.reasonMinLength,
          maxLength: ListingFieldValidators.reasonMaxLength,
        ),
      ],
    );
  }

  Widget _buildPhotoSection() {
    const emeraldBright = Color(0xFF22C55E);
    const emeraldDeep = Color(0xFF15803D);
    final count = _photoSlots.length;
    final canAddMore = count < ImageProcessingService.maxPhotosPerListing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Listing Photos (Up to 5)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: emeraldBright.withOpacity(0.55)),
              ),
              child: Text(
                '$count/${ImageProcessingService.maxPhotosPerListing} photos',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: emeraldDeep,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Tap "Set Cover" on any photo to choose your Cover image. Removed photos are deleted from storage on save.',
          style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 8),
        const PhotoPrivacyTipStrip(),
        const SizedBox(height: 10),
        if (_isSaving && _saveProgressText.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: emeraldBright.withOpacity(0.45)),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: emeraldDeep),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _saveProgressText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: emeraldDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (int i = 0; i < count; i++)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      children: [
                        GestureDetector(
                          onTap: (_isSaving || i == 0) ? null : () => _setAsCover(i),
                          child: MouseRegion(
                            cursor: (_isSaving || i == 0)
                                ? SystemMouseCursors.basic
                                : SystemMouseCursors.click,
                            child: Container(
                              width: 104,
                              height: 104,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: i == 0 ? emeraldBright : AppTheme.borderLight,
                                  width: i == 0 ? 2.2 : 1,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: _photoSlots[i].localBytes != null
                                    ? Image.memory(
                                        _photoSlots[i].localBytes!,
                                        width: 104,
                                        height: 104,
                                        fit: BoxFit.cover,
                                      )
                                    : Image.network(
                                        _photoSlots[i].existingUrl!,
                                        width: 104,
                                        height: 104,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 104,
                                          height: 104,
                                          color: AppTheme.lightMintBg,
                                          child: const Icon(
                                            Icons.image_not_supported_rounded,
                                            color: AppTheme.textMuted,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                        if (i == 0)
                          Positioned(
                            top: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [emeraldDeep, emeraldBright],
                                ),
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.25),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.star_rounded, size: 11, color: Colors.white),
                                  SizedBox(width: 2.5),
                                  Text(
                                    'Cover',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Positioned(
                            left: 5,
                            right: 5,
                            bottom: 5,
                            child: InkWell(
                              onTap: _isSaving ? null : () => _setAsCover(i),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.68),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.star_border_rounded, size: 11, color: emeraldBright),
                                    SizedBox(width: 3),
                                    Text(
                                      'Set Cover',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 5,
                          right: 5,
                          child: InkWell(
                            onTap: _isSaving ? null : () => _removePhotoAt(i),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.68),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (count > 1) ...[
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 104,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'Move left',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 30, minHeight: 26),
                              iconSize: 18,
                              icon: Icon(
                                Icons.chevron_left_rounded,
                                color: (_isSaving || i == 0)
                                    ? const Color(0xFFCBD5E1)
                                    : AppTheme.textDark,
                              ),
                              onPressed: (_isSaving || i == 0)
                                  ? null
                                  : () => _swapPhotoSlots(i, i - 1),
                            ),
                            Text(
                              '${i + 1}/$count',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Move right',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 30, minHeight: 26),
                              iconSize: 18,
                              icon: Icon(
                                Icons.chevron_right_rounded,
                                color: (_isSaving || i == count - 1)
                                    ? const Color(0xFFCBD5E1)
                                    : AppTheme.textDark,
                              ),
                              onPressed: (_isSaving || i == count - 1)
                                  ? null
                                  : () => _swapPhotoSlots(i, i + 1),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              if (canAddMore)
                InkWell(
                  onTap: _isSaving ? null : _pickAdditionalPhotos,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: emeraldBright.withOpacity(0.65),
                        width: 1.4,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_a_photo_outlined, color: emeraldDeep, size: 24),
                        const SizedBox(height: 6),
                        Text(
                          count == 0 ? 'Add Photos' : 'Add Photo',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: emeraldDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EditablePhotoSlot {
  final String? existingUrl;
  final Uint8List? localBytes;

  const _EditablePhotoSlot._({this.existingUrl, this.localBytes});

  factory _EditablePhotoSlot.existing(String url) =>
      _EditablePhotoSlot._(existingUrl: url);

  factory _EditablePhotoSlot.local(Uint8List bytes) =>
      _EditablePhotoSlot._(localBytes: bytes);
}
