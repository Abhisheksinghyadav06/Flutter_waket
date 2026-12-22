import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waket/data/models/event_model.dart';
import 'package:waket/features/vendor/screens/EventSiteScreen.dart';
import 'package:waket/providers/auth_provider.dart';
import 'package:waket/providers/vendor_provider.dart';

class CreateEventScreen extends StatefulWidget {
  const CreateEventScreen({super.key});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;

  // Location and coordinate state variables
  double? _selectedLatitude;
  double? _selectedLongitude;
  final TextEditingController _locationController = TextEditingController();

  // Method to launch the map picker screen and capture selected data
  Future<void> _openLocationPicker(BuildContext context) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            EventSiteScreen(initialAddress: _locationController.text),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      setState(() {
        _selectedLatitude = result['latitude'];
        _selectedLongitude = result['longitude'];
        _locationController.text = result['address'];
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF003EC7),
              onPrimary: Colors.white,
              onSurface: Color(0xFF1A1C1E),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateController.text =
            "${picked.day.toString().padLeft(2, '0')}/"
            "${picked.month.toString().padLeft(2, '0')}/"
            "${picked.year}";
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF003EC7)),
          ),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
            child: child!,
          ),
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedTime = picked;
        _timeController.text = picked.format(context);
      });
    }
  }

  // Premium Theme Colors
  static const Color _primary = Color(0xFF003EC7);
  static const Color _bgSurface = Color(0xFFF4F6F9);
  static const Color _textDark = Color(0xFF1F2024);
  static const Color _textVariant = Color(0xFF737688);
  static const Color _inputBg = Color(0xFFF8F9FA);

  // State variables
  String _selectedCategory = 'Wedding';
  double _waiterCount = 12;

  final TextEditingController _eventNameController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _paymentController = TextEditingController();

  final List<String> _categories = [
    'Wedding',
    'Corporate',
    'Birthday',
    'Reception',
    'Lunch',
    'Breakfast',
    'Dinner',
    'Other',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgSurface,
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Page Header
            const Text(
              'Event Logistics',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: _primary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Provide details for your upcoming event to begin staffing.',
              style: TextStyle(fontSize: 14, color: _textVariant),
            ),
            const SizedBox(height: 28),

            // Section 1: Basic Information
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('EVENT NAME', Icons.event_note),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _eventNameController,
                    hintText: 'e.g. Grand Ballroom Gala',
                    prefixIcon: Icons.edit_outlined,
                  ),
                  const SizedBox(height: 24),

                  _buildLabel('EVENT CATEGORY', Icons.category_outlined),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _categories.map((category) {
                      final isSelected = _selectedCategory == category;
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _selectedCategory = category),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? _primary : _inputBg,
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: isSelected
                                  ? _primary
                                  : Colors.grey.shade200,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: _primary.withValues(alpha: 0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : [],
                          ),
                          child: Text(
                            category,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? Colors.white : _textDark,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Section 2: Location, Date & Time
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('LOCATION', Icons.location_on),
                  const SizedBox(height: 8),
                  // Clicking this field automatically triggers the interactive map picker
                  GestureDetector(
                    onTap: () => _openLocationPicker(context),
                    child: AbsorbPointer(
                      child: _buildTextField(
                        controller: _locationController,
                        hintText: 'Search venue address or tap to pick pin...',
                        prefixIcon: Icons.location_on,
                        prefixIconColor: const Color.fromARGB(255, 247, 32, 8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('EVENT DATE', Icons.calendar_month),
                            const SizedBox(height: 8),
                            _buildTextField(
                              hintText: 'Select Date',
                              controller: _dateController,
                              prefixIcon: Icons.calendar_today_outlined,
                              prefixIconColor: _primary,
                              readOnly: true,
                              onTap: _pickDate,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLabel('START TIME', Icons.access_time),
                            const SizedBox(height: 8),
                            _buildTextField(
                              hintText: 'Select Time',
                              controller: _timeController,
                              prefixIcon: Icons.access_time_filled,
                              prefixIconColor: _primary,
                              readOnly: true,
                              onTap: _pickTime,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  _buildLabel(
                    'PAYMENT PER WAITER (₹)',
                    Icons.payments_outlined,
                  ),
                  const SizedBox(height: 8),
                  _buildTextField(
                    controller: _paymentController,
                    hintText: 'e.g. 1500',
                    prefixIcon: Icons.currency_rupee,
                    prefixIconColor: _primary,
                    keyboardType: TextInputType.number,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Section 3: Staffing Requirements
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildLabel('STAFF REQUIRED', Icons.people_alt_outlined),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _waiterCount.toInt().toString(),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: _primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: _primary,
                      inactiveTrackColor: const Color(0xFFE8E8EA),
                      thumbColor: _primary,
                      trackHeight: 8.0,
                      overlayColor: _primary.withOpacity(0.2),
                      valueIndicatorTextStyle: const TextStyle(
                        color: Colors.white,
                      ),
                    ),
                    child: Slider(
                      value: _waiterCount,
                      min: 1,
                      max: 100,
                      divisions: 99,
                      label: _waiterCount.round().toString(),
                      onChanged: (val) => setState(() => _waiterCount = val),
                    ),
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '1 Staff',
                        style: TextStyle(
                          color: _textVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '100 Staff',
                        style: TextStyle(
                          color: _textVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Action Button
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton(
                onPressed: _handleCreateEvent,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  elevation: 4,
                  shadowColor: _primary.withOpacity(0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'CREATE EVENT',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    SizedBox(width: 12),
                    Icon(Icons.rocket_launch, size: 22),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // --- LOGIC HANDLING ---
  Future<void> _handleCreateEvent() async {
    try {
      final vendorId = context.read<AuthProvider>().currentUser!.uid;

      if (_eventNameController.text.trim().isEmpty) {
        _showError("Please enter an event name");
        return;
      }
      if (_locationController.text.trim().isEmpty) {
        _showError("Please select a venue location");
        return;
      }
      if (_selectedDate == null) {
        _showError("Please select an event date");
        return;
      }
      if (_selectedTime == null) {
        _showError("Please select an event time");
        return;
      }
      if (_paymentController.text.trim().isEmpty) {
        _showError("Please enter payment per waiter");
        return;
      }

      final int waiterRate = int.tryParse(_paymentController.text.trim()) ?? 0;
      final int waiterRequired = _waiterCount.toInt();

      final event = EventModel(
        id: "",
        vendorId: vendorId,
        eventName: _eventNameController.text.trim(),
        category: _selectedCategory,
        location: _locationController.text.trim(),
        latitude: _selectedLatitude ?? 28.6139, // Saved Latitude
        longitude: _selectedLongitude ?? 77.2090, // Saved Longitude
        eventDate: _selectedDate!,
        startTime: _timeController.text.trim(),
        endTime: "",
        waiterRequired: waiterRequired,
        waiterRate: waiterRate,
        estimatedBudget: waiterRate * waiterRequired,
        assignedCount: 0,
        acceptedCount: 0,
        checkedInCount: 0,
        absentCount: 0,
        status: "upcoming",
        createdAt: Timestamp.now(),
        rejectedCount: 0,
        eventStatus: 'upcoming',
      );

      bool success = await context.read<VendorProvider>().createEvent(event);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Event created successfully!"),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      } else {
        _showError("Failed to create event. Please try again.");
      }
    } catch (e) {
      debugPrint("Create Event Error: $e");
      _showError("An error occurred: $e");
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- UI HELPERS ---

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: _textDark, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        'Create Event',
        style: TextStyle(
          color: _textDark,
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(color: Colors.grey.shade200, height: 1),
      ),
    );
  }

  Widget _buildSectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 237, 242, 246),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color.fromARGB(255, 43, 104, 246)),
      ),
      child: child,
    );
  }

  Widget _buildLabel(String text, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _primary),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            color: Color.fromARGB(255, 56, 58, 67),
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String hintText,
    IconData? prefixIcon,
    Color prefixIconColor = _textVariant,
    TextEditingController? controller,
    TextInputType keyboardType = TextInputType.text,
    bool readOnly = false,
    VoidCallback? onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _inputBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color.fromARGB(255, 48, 27, 238)),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        readOnly: readOnly,
        onTap: onTap,
        style: const TextStyle(
          fontSize: 15,
          color: _textDark,
          fontWeight: FontWeight.bold,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: Colors.grey.shade400,
            fontWeight: FontWeight.normal,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          prefixIcon: prefixIcon != null
              ? Icon(prefixIcon, color: prefixIconColor, size: 20)
              : null,
        ),
      ),
    );
  }
}
