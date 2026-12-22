// ignore_for_file: library_private_types_in_public_api

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class WaiterTrackingScreen extends StatefulWidget {
  const WaiterTrackingScreen({super.key});

  @override
  _WaiterTrackingScreenState createState() => _WaiterTrackingScreenState();
}

class _WaiterTrackingScreenState extends State<WaiterTrackingScreen> {
  late IO.Socket _socket;
  GoogleMapController? _mapController;
  late LatLng _currentLocation =
          LatLng(28.6139, 77.2090), // Opens in Delhi initially
      zoomLevel = 15.0 as LatLng;
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _initSocketConnection();
    _startGpsTracking();
  }

  void _initSocketConnection() {
    // Replace with your backend server URI
    _socket = IO.io('https://your-backend-server.com', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true,
    });
  }

  void _startGpsTracking() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    // Listen to continuous position updates
    Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters moved
      ),
    ).listen((Position position) {
      LatLng pos = LatLng(position.latitude, position.longitude);

      setState(() {
        _currentLocation = pos;
        _markers = {
          Marker(
            markerId: MarkerId('waiter_marker'),
            position: pos,
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),
          ),
        };
      });

      // Transmit live coordinates to backend
      _socket.emit('update_waiter_location', {
        'latitude': position.latitude,
        'longitude': position.longitude,
      });

      _mapController?.animateCamera(CameraUpdate.newLatLng(pos));
    });
  }

  @override
  void dispose() {
    _socket.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Live Waiter Tracking')),
      body: GoogleMap(
        onMapCreated: (controller) => _mapController = controller,
        initialCameraPosition: CameraPosition(
          target: _currentLocation,
          zoom: 15,
        ),
        markers: _markers,
        myLocationEnabled: true,
      ),
    );
  }
}
