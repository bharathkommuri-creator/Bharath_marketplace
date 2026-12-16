import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../services/image_processing_service.dart';
import '../../services/location_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import 'widgets/char_counter_pill.dart';
import 'widgets/deposit_recovery_indicator.dart';
import 'widgets/map_url_input_field.dart';

class CreateListingScreen extends StatefulWidget {
  const CreateListingScreen({super.key});

  @override
  State<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends State<CreateListingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _providerController = TextEditingController();
  final _providerPhoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _originalPriceController = TextEditingController();
  final _depositPaidController = TextEditingController();
  final _resalePriceController = TextEditingController();
  final _reasonController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _mapUrlController = TextEditingController();

  String _selectedCategory = 'Hotels';
  DateTime _eventDate = DateTime.now().add(const Duration(days: 14));
  int _calculatedDiscount = 0;
  final List<Uint8List> _pickedPhotos = [];
  bool _isUploading = false;
  String _uploadProgressText = '';
  bool _isHoveringUpload = false;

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

  Future<void> _pickImages() async {
    final remaining =
        ImageProcessingService.maxPhotosPerListing - _pickedPhotos.length;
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

    // On Web Browser or Desktop, directly open native multi-file selector
    if (kIsWeb || MediaQuery.of(context).size.width >= 600) {
      final files = await picker.pickMultiImage();
      await _appendPickedFiles(files, remaining);
      return;
    }

    // On mobile devices, offer Multi-Photo Gallery or Camera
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
              'Add Listing Photos (${_pickedPhotos.length}/5)',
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
      await _appendPickedFiles(files, remaining);
    } else {
      final shot = await picker.pickImage(source: ImageSource.camera);
      if (shot != null) {
        await _appendPickedFiles([shot], remaining);
      }
    }
  }

  Future<void> _appendPickedFiles(List<XFile> files, int remaining) async {
    if (files.isEmpty) return;

    final toAdd = <Uint8List>[];
    int oversizedCount = 0;
    final capped = files.length > remaining;

    for (final file in files.take(remaining)) {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) continue;
      if (bytes.lengthInBytes > ImageProcessingService.maxRawFileSizeBytes) {
        oversizedCount++;
        continue;
      }
      toAdd.add(bytes);
    }

    if (!mounted) return;
    if (toAdd.isNotEmpty) {
      setState(() {
        _pickedPhotos.addAll(toAdd);
      });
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

  void _recalculateDiscount() {
    final orig = double.tryParse(_originalPriceController.text) ?? 0;
    final resell = double.tryParse(_resalePriceController.text) ?? 0;

    if (orig > 0 && resell > 0 && orig > resell) {
      setState(() {
        _calculatedDiscount = (((orig - resell) / orig) * 100).round();
      });
    } else {
      setState(() {
        _calculatedDiscount = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final marketplace = Provider.of<MarketplaceProvider>(context, listen: false);
    final isDesktop = MediaQuery.of(context).size.width >= 768;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 0.5,
        titleSpacing: 16,
        leading: IconButton(
          tooltip: 'Back to Marketplace',
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppTheme.lightMintBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.arrow_back_rounded, color: AppTheme.darkForest, size: 20),
          ),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              Navigator.pushReplacementNamed(context, '/');
            }
          },
        ),
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo.png',
              width: 26,
              height: 26,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            const Text(
              'ResaleHub',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.darkForest,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.lightMintBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Post Free Ad',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryGreen),
              ),
            ),
          ],
        ),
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
                    // Header Title
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.lightMintBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.post_add_rounded, color: AppTheme.primaryGreen, size: 24),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Create New Resale Listing',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.darkForest,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Resell your cancelled or unused booking safely with direct buyer contact & host verification.',
                                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Info Notice Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.verified_user_outlined, color: AppTheme.primaryGreen, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Service provider phone number and booking description will help buyers verify details immediately.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF166534),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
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

                    // Reason for Reselling
                    _buildReasonField(),
                    const SizedBox(height: 20),

                    // Section 4: Visuals & Documents
                    _buildPhotoUploadSection(),
                    const SizedBox(height: 24),

                    // Post Ad CTA Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        icon: _isUploading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.check_circle_outline_rounded, size: 20),
                        label: Text(
                          _isUploading
                              ? (_uploadProgressText.isNotEmpty
                                  ? _uploadProgressText
                                  : 'Publishing Ad...')
                              : 'Publish Resale Ad',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _isUploading
                            ? null
                            : () async {
                                if (_formKey.currentState!.validate()) {
                                  final uploadedUrls = <String>[];
                                  try {
                                    setState(() {
                                      _isUploading = true;
                                      _uploadProgressText = _pickedPhotos.isEmpty
                                          ? 'Publishing Ad...'
                                          : 'Optimizing photo 1/${_pickedPhotos.length}...';
                                    });

                                    final auth = Provider.of<AuthProvider>(context, listen: false);
                                    final seller = auth.currentProfile;
                                    if (seller == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Please log in first to post an ad.')),
                                      );
                                      return;
                                    }

                                    // Compress, watermark (bottom-right), and upload up to 5 photos
                                    for (int i = 0; i < _pickedPhotos.length; i++) {
                                      if (mounted) {
                                        setState(() {
                                          _uploadProgressText =
                                              'Optimizing & uploading ${i + 1}/${_pickedPhotos.length}...';
                                        });
                                      }
                                      final watermarkedBytes =
                                          await ImageProcessingService.processAndWatermark(
                                        _pickedPhotos[i],
                                      );
                                      final uploadedUrl =
                                          await StorageService.uploadListingImageBytes(
                                        bytes: watermarkedBytes,
                                        extension: 'jpg',
                                        userId: seller.id,
                                      );
                                      uploadedUrls.add(uploadedUrl);
                                    }

                                    if (mounted) {
                                      setState(() => _uploadProgressText = 'Saving Listing...');
                                    }

                                    await marketplace.addListing(
                                      sellerId: seller.id,
                                      sellerName: seller.fullName,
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
                                      imageUrl: uploadedUrls.isNotEmpty ? uploadedUrls.first : '',
                                      imageUrls: uploadedUrls,
                                      mapUrl: _mapUrlController.text.trim(),
                                    );

                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('✓ Listing posted successfully!'),
                                        backgroundColor: AppTheme.primaryGreen,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                    Navigator.pop(context);
                                  } on ArgumentError catch (e) {
                                    if (uploadedUrls.isNotEmpty) {
                                      await StorageService.deleteListingImages(uploadedUrls);
                                    }
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Validation error: ${e.message}'),
                                        backgroundColor: Colors.red.shade700,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  } on StateError catch (e) {
                                    if (uploadedUrls.isNotEmpty) {
                                      await StorageService.deleteListingImages(uploadedUrls);
                                    }
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(e.message),
                                        backgroundColor: Colors.red.shade700,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  } catch (e) {
                                    if (uploadedUrls.isNotEmpty) {
                                      await StorageService.deleteListingImages(uploadedUrls);
                                    }
                                    if (!context.mounted) return;
                                    final msg = e.toString().replaceFirst('Exception: ', '');
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Failed to post listing: $msg'),
                                        backgroundColor: Colors.red.shade700,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(() {
                                        _isUploading = false;
                                        _uploadProgressText = '';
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
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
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
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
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
            hintText: 'e.g. +91 98765 43210 (Front desk / Reservation Helpline)',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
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

        // City Quick-Pick Chips (OLX style)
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
        const Row(
          children: [
            Expanded(child: Divider(color: AppTheme.borderLight)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Text('or type your area', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
            ),
            Expanded(child: Divider(color: AppTheme.borderLight)),
          ],
        ),
        const SizedBox(height: 10),

        // Manual location text input
        TextFormField(
          controller: _locationController,
          onChanged: (_) => setState(() {}), // rebuild chips to reflect selected
          decoration: InputDecoration(
            hintText: 'e.g. Banjara Hills, Hyderabad or Candolim, Goa',
            hintStyle: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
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
            hintText: 'e.g. 5000',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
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
            hintText: 'e.g. 10000',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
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
        const Text('Your Resale Price (₹)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _resalePriceController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: 'e.g. 6500 (Discounted)',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            prefixIcon: const Icon(Icons.price_check_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onChanged: (_) => _recalculateDiscount(),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Required';
            final resell = double.tryParse(v);
            if (resell == null || resell <= 0) return 'Must be > 0';
            final orig = double.tryParse(_originalPriceController.text) ?? 0;
            if (orig > 0 && resell >= orig) {
              final inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
              return 'Must be less than original (${inr.format(orig)})';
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
            hintText: 'e.g. Deluxe Room with complimentary buffet breakfast, ocean view balcony, airport pickup, and access to private beach club included in reservation.',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            prefixIcon: const Icon(Icons.description_outlined, color: AppTheme.primaryGreen, size: 20),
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
            hintText: 'e.g. Sudden travel date change / Unable to attend the event.',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            prefixIcon: const Icon(Icons.note_alt_outlined, color: AppTheme.primaryGreen, size: 20),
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

  void _setAsCover(int index) {
    if (index <= 0 || index >= _pickedPhotos.length) return;
    setState(() {
      final selected = _pickedPhotos.removeAt(index);
      _pickedPhotos.insert(0, selected);
    });
  }

  void _swapPhotos(int fromIndex, int toIndex) {
    if (fromIndex < 0 ||
        fromIndex >= _pickedPhotos.length ||
        toIndex < 0 ||
        toIndex >= _pickedPhotos.length) {
      return;
    }
    setState(() {
      final temp = _pickedPhotos[fromIndex];
      _pickedPhotos[fromIndex] = _pickedPhotos[toIndex];
      _pickedPhotos[toIndex] = temp;
    });
  }

  // --- Multi-Photo Upload Area (Up to 5 Photos) ---
  Widget _buildPhotoUploadSection() {
    const emeraldBright = Color(0xFF22C55E);
    const emeraldDeep = Color(0xFF15803D);
    final count = _pickedPhotos.length;
    final canAddMore = count < ImageProcessingService.maxPhotosPerListing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Listing Photos (Optional — up to 5)',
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
          'Tap "Set Cover" on any photo to choose your Cover image. Raw photos up to 10 MB are auto-compressed & watermarked.',
          style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 8),
        const PhotoPrivacyTipStrip(),
        const SizedBox(height: 10),
        if (_isUploading && _uploadProgressText.isNotEmpty)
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
                    _uploadProgressText,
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
        if (count == 0)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _isHoveringUpload = true),
            onExit: (_) => setState(() => _isHoveringUpload = false),
            child: GestureDetector(
              onTap: _isUploading ? null : _pickImages,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 132,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: _isHoveringUpload ? const Color(0xFFDCFCE7) : const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _isHoveringUpload ? emeraldDeep : emeraldBright.withOpacity(0.55),
                    width: _isHoveringUpload ? 2.0 : 1.2,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(50),
                        boxShadow: [
                          BoxShadow(
                            color: emeraldDeep.withOpacity(0.12),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 28,
                        color: emeraldDeep,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Click to select up to 5 photos',
                      style: TextStyle(
                        color: emeraldDeep,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Supports JPG, PNG, WebP (up to 10 MB each)',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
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
                            onTap: (_isUploading || i == 0) ? null : () => _setAsCover(i),
                            child: MouseRegion(
                              cursor: (_isUploading || i == 0)
                                  ? SystemMouseCursors.basic
                                  : SystemMouseCursors.click,
                              child: Container(
                                width: 108,
                                height: 108,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: i == 0 ? emeraldBright : AppTheme.borderLight,
                                    width: i == 0 ? 2.2 : 1,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(
                                    _pickedPhotos[i],
                                    width: 108,
                                    height: 108,
                                    fit: BoxFit.cover,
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
                                onTap: _isUploading ? null : () => _setAsCover(i),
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
                              onTap: _isUploading
                                  ? null
                                  : () {
                                      setState(() {
                                        _pickedPhotos.removeAt(i);
                                      });
                                    },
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
                          width: 108,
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
                                  color: (_isUploading || i == 0)
                                      ? const Color(0xFFCBD5E1)
                                      : AppTheme.textDark,
                                ),
                                onPressed: (_isUploading || i == 0)
                                    ? null
                                    : () => _swapPhotos(i, i - 1),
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
                                  color: (_isUploading || i == count - 1)
                                      ? const Color(0xFFCBD5E1)
                                      : AppTheme.textDark,
                                ),
                                onPressed: (_isUploading || i == count - 1)
                                    ? null
                                    : () => _swapPhotos(i, i + 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                if (canAddMore)
                  InkWell(
                    onTap: _isUploading ? null : _pickImages,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: emeraldBright.withOpacity(0.65),
                          width: 1.4,
                        ),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined, color: emeraldDeep, size: 24),
                          SizedBox(height: 6),
                          Text(
                            'Add Photo',
                            style: TextStyle(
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
