import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class EventLocationPickerScreen extends StatefulWidget {
  final String initialAddress;
  const EventLocationPickerScreen({super.key, required this.initialAddress});

  @override
  State<EventLocationPickerScreen> createState() =>
      _EventLocationPickerScreenState();
}

class _EventLocationPickerScreenState extends State<EventLocationPickerScreen> {
  LatLng _selectedPosition = const LatLng(28.6139, 77.2090); // Default fallback
  GoogleMapController? _mapController;
  late TextEditingController _manualAddressController;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _manualAddressController = TextEditingController(
      text: widget.initialAddress,
    );
    _determinePosition();
  }

  Future<void> _determinePosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _isLoading = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _isLoading = false);
          return;
        }
      }

      Position position = await Geolocator.getCurrentPosition();
      setState(() {
        _selectedPosition = LatLng(position.latitude, position.longitude);
        _isLoading = false;
      });
      _mapController?.animateCamera(CameraUpdate.newLatLng(_selectedPosition));
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Event Venue'),
        backgroundColor: const Color(0xFF003EC7),
        actions: [
          IconButton(
            icon: const Icon(Icons.check, color: Colors.white),
            onPressed: () {
              Navigator.pop(context, {
                'latitude': _selectedPosition.latitude,
                'longitude': _selectedPosition.longitude,
                'address': _manualAddressController.text.isEmpty
                    ? 'Lat: ${_selectedPosition.latitude.toStringAsFixed(4)}, Lng: ${_selectedPosition.longitude.toStringAsFixed(4)}'
                    : _manualAddressController.text,
              });
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                GoogleMap(
                  onMapCreated: (controller) => _mapController = controller,
                  initialCameraPosition: CameraPosition(
                    target: _selectedPosition,
                    zoom: 15,
                  ),
                  onTap: (pos) {
                    setState(() {
                      _selectedPosition = pos;
                      _manualAddressController.text =
                          'Pin Location (${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)})';
                    });
                  },
                  markers: {
                    Marker(
                      markerId: const MarkerId('venue_pin'),
                      position: _selectedPosition,
                      draggable: true,
                      onDragEnd: (newPos) {
                        setState(() {
                          _selectedPosition = newPos;
                          _manualAddressController.text =
                              'Pin Location (${newPos.latitude.toStringAsFixed(4)}, ${newPos.longitude.toStringAsFixed(4)})';
                        });
                      },
                    ),
                  },
                  myLocationEnabled: true,
                  myLocationButtonEnabled: true,
                ),
                // Top Search / Manual Entry Box
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _manualAddressController,
                      decoration: const InputDecoration(
                        hintText: 'Type address or tap map to drop pin',
                        border: InputBorder.none,
                        icon: Icon(Icons.search, color: Color(0xFF003EC7)),
                      ),
                    ),
                  ),
                ),
                // Bottom Confirmation Button
                Positioned(
                  bottom: 24,
                  left: 16,
                  right: 16,
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003EC7),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(context, {
                          'latitude': _selectedPosition.latitude,
                          'longitude': _selectedPosition.longitude,
                          'address': _manualAddressController.text.isEmpty
                              ? 'Lat: ${_selectedPosition.latitude.toStringAsFixed(4)}, Lng: ${_selectedPosition.longitude.toStringAsFixed(4)}'
                              : _manualAddressController.text,
                        });
                      },
                      child: const Text(
                        'Confirm Location',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
