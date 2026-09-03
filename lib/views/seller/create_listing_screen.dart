import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/marketplace_provider.dart';
import '../../services/location_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_theme.dart';
import '../feed/marketplace_feed_screen.dart';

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
  Uint8List? _pickedImageBytes;
  String? _pickedImageExt;
  bool _isUploading = false;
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

  Future<void> _pickImage() async {
    final picker = ImagePicker();

    // On Web Browser or Desktop, directly open native file selector without mobile sheet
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
          _pickedImageBytes = bytes;
          _pickedImageExt = ext;
        });
      }
      return;
    }

    // On mobile devices, offer Camera or Gallery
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
            const Text(
              'Add Listing Photo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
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
        _pickedImageBytes = bytes;
        _pickedImageExt = ext;
      });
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
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const MarketplaceFeedScreen()),
              );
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
                          _isUploading ? 'Uploading Photos...' : 'Publish Resale Ad',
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
                                  try {
                                    setState(() => _isUploading = true);

                                    final auth = Provider.of<AuthProvider>(context, listen: false);
                                    final seller = auth.currentProfile;
                                    if (seller == null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Please log in first to post an ad.')),
                                      );
                                      return;
                                    }

                                    // Upload image if picked locally
                                    String imageUrl = '';
                                    if (_pickedImageBytes != null) {
                                      imageUrl = await StorageService.uploadListingImageBytes(
                                        bytes: _pickedImageBytes!,
                                        extension: _pickedImageExt ?? 'jpg',
                                        userId: seller.id,
                                      );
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
                                      imageUrl: imageUrl,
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
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Validation error: ${e.message}'),
                                        backgroundColor: Colors.red.shade700,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  } on StateError catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(e.message),
                                        backgroundColor: Colors.red.shade700,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  } catch (e) {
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
                                    if (mounted) setState(() => _isUploading = false);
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
            hintText: 'e.g. 500',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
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
            hintText: 'e.g. 1000',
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
        const Text('Your Resale Price (\$)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _resalePriceController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: 'e.g. 650 (Discounted)',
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
            if (orig > 0 && resell >= orig) return 'Must be less than original (\$$orig)';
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
        const Text('Detailed Description & Inclusions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
        const SizedBox(height: 6),
        TextFormField(
          controller: _descriptionController,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(
            hintText: 'e.g. Deluxe Room with complimentary buffet breakfast, ocean view balcony, airport pickup, and access to private beach club included in reservation.',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            prefixIcon: const Icon(Icons.description_outlined, color: AppTheme.primaryGreen, size: 20),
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
          maxLines: 2,
          maxLength: 200,
          decoration: InputDecoration(
            hintText: 'e.g. Sudden travel date change / Unable to attend the event.',
            hintStyle: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            prefixIcon: const Icon(Icons.note_alt_outlined, color: AppTheme.primaryGreen, size: 20),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }

  // --- Photo Upload Area: Desktop Drag & Drop / File Browser ---
  Widget _buildPhotoUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Listing Photo (Optional)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark),
        ),
        const SizedBox(height: 6),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHoveringUpload = true),
          onExit: (_) => setState(() => _isHoveringUpload = false),
          child: GestureDetector(
            onTap: _pickImage,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: _pickedImageBytes != null ? 200 : 130,
              width: double.infinity,
              decoration: BoxDecoration(
                color: _pickedImageBytes != null
                    ? Colors.black87
                    : (_isHoveringUpload ? const Color(0xFFDCFCE7) : const Color(0xFFF0FDF4)),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _isHoveringUpload ? AppTheme.primaryGreen : AppTheme.primaryGreen.withOpacity(0.4),
                  width: _isHoveringUpload ? 2.0 : 1.2,
                ),
              ),
              child: _pickedImageBytes != null
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Image.memory(
                            _pickedImageBytes!,
                            fit: BoxFit.contain,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Row(
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: AppTheme.textDark,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.replay_rounded, size: 14),
                                label: const Text('Change', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                onPressed: _pickImage,
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red.shade600,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.delete_outline_rounded, size: 14),
                                label: const Text('Remove', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                onPressed: () {
                                  setState(() {
                                    _pickedImageBytes = null;
                                    _pickedImageExt = null;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(50),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primaryGreen.withOpacity(0.12),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.cloud_upload_outlined,
                            size: 28,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Click to browse photo from your computer / files',
                          style: TextStyle(
                            color: AppTheme.primaryGreen,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Supports JPG, PNG, WebP (up to 10MB)',
                          style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
