import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/resale_listing.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../services/location_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';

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
  late String _currentImageUrl;
  int _calculatedDiscount = 0;
  Uint8List? _newPickedImageBytes;
  String? _newPickedImageExt;
  bool _isSaving = false;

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
    _currentImageUrl = b.imageUrl;
    _recalculateDiscount();
  }

  @override
  void dispose() {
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

  Future<void> _pickNewImage() async {
    final picker = ImagePicker();
    if (kIsWeb || MediaQuery.of(context).size.width >= 600) {
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1200,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        final ext = picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
        setState(() {
          _newPickedImageBytes = bytes;
          _newPickedImageExt = ext;
        });
      }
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
            const Text('Change Listing Photo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppTheme.primaryGreen),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppTheme.primaryGreen),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await picker.pickImage(source: source, imageQuality: 80, maxWidth: 1200);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      final ext = picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
      setState(() {
        _newPickedImageBytes = bytes;
        _newPickedImageExt = ext;
      });
    }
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
                          if (_calculatedDiscount > 0) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: AppTheme.lightMintBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.primaryGreen.withOpacity(0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.local_offer_rounded, color: AppTheme.primaryGreen, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Calculated Savings for Buyer: -$_calculatedDiscount% OFF',
                                    style: const TextStyle(
                                      color: AppTheme.primaryGreen,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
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
                          _isSaving ? 'Saving Changes...' : 'Save & Update Ad',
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
                                  try {
                                    setState(() => _isSaving = true);
                                    final auth = Provider.of<AuthProvider>(context, listen: false);
                                    final seller = auth.currentProfile;
                                    if (seller == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Please log in first.')),
                                      );
                                      return;
                                    }

                                    // If a new photo was picked, upload it to storage
                                    String finalImageUrl = _currentImageUrl;
                                    if (_newPickedImageBytes != null) {
                                      finalImageUrl = await StorageService.uploadListingImageBytes(
                                        bytes: _newPickedImageBytes!,
                                        extension: _newPickedImageExt ?? 'jpg',
                                        userId: seller.id,
                                      );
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
                                      imageUrl: finalImageUrl,
                                      mapUrl: _mapUrlController.text.trim(),
                                    );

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
                                    if (mounted) setState(() => _isSaving = false);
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
          validator: (v) => v == null || v.trim().isEmpty ? 'Title is required' : null,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.location_on_outlined, size: 14, color: Color(0xFF166534)),
            SizedBox(width: 4),
            Text(
              'Google Maps Location Link (Optional)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _mapUrlController,
          decoration: InputDecoration(
            hintText: 'e.g. https://maps.app.goo.gl/... or paste Google Maps link',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            prefixIcon: const Icon(Icons.map_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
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
        const Text('Deposit Paid (\$)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _depositPaidController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.attach_money_rounded, color: AppTheme.primaryGreen, size: 20),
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
        const Text('Original Total Price (\$)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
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
        const Text('Resale Asking Price (\$)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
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
        const Text('Booking Description & Inclusions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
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
          decoration: InputDecoration(
            hintText: 'e.g. Travel dates rescheduled due to business meeting',
            prefixIcon: const Icon(Icons.help_outline_rounded, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: (v) => v == null || v.trim().isEmpty ? 'Reason is required' : null,
        ),
      ],
    );
  }

  Widget _buildPhotoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Listing Photo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 8),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            children: [
              // Photo Preview
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _newPickedImageBytes != null
                    ? Image.memory(
                        _newPickedImageBytes!,
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                      )
                    : (_currentImageUrl.isNotEmpty
                        ? Image.network(
                            _currentImageUrl,
                            width: 90,
                            height: 90,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 90,
                              height: 90,
                              color: AppTheme.lightMintBg,
                              child: const Icon(Icons.image_not_supported_rounded, color: AppTheme.textMuted),
                            ),
                          )
                        : Container(
                            width: 90,
                            height: 90,
                            color: AppTheme.lightMintBg,
                            child: const Icon(Icons.photo_rounded, color: AppTheme.primaryGreen),
                          )),
              ),
              const SizedBox(width: 16),

              // Change Photo Action
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _newPickedImageBytes != null ? 'New Photo Selected' : 'Current Photo Attached',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _newPickedImageBytes != null
                          ? 'Will replace current photo upon saving.'
                          : 'You can replace this photo with a new one.',
                      style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryGreen,
                        side: const BorderSide(color: AppTheme.primaryGreen),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.photo_camera_rounded, size: 16),
                      label: Text(_newPickedImageBytes != null ? 'Change Photo Again' : 'Upload New Photo', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      onPressed: _pickNewImage,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
