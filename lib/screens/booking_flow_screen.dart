
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_api_service.dart';
import '../services/user_session.dart';
import '../services/sub_services_api_service.dart';

const Color bookingNavy = Color(0xFF0B1F3A);
const Color bookingBlue = Color(0xFF1261A0);
const Color bookingOrange = Color(0xFFFF7A00);
const Color bookingBackground = Color(0xFFF7F9FC);

class BookingAddress {
  final String id;
  final String label;
  final String city;
  final String line1;
  final String line2;
  final String landmark;
  final String postalCode;
  final bool isDefault;

  const BookingAddress({
    required this.id,
    required this.label,
    required this.city,
    required this.line1,
    required this.line2,
    required this.landmark,
    required this.postalCode,
    this.isDefault = false,
  });

  factory BookingAddress.fromJson(Map value) {
    final cityValue = value['city_id'];

    return BookingAddress(
      id: (value['_id'] ?? '').toString(),
      label: (value['label'] ?? 'OTHER').toString(),
      city: cityValue is Map
          ? (cityValue['city_name'] ?? '').toString()
          : (value['city'] ?? '').toString(),
      line1: (value['address_line1'] ?? '').toString(),
      line2: (value['address_line2'] ?? '').toString(),
      landmark: (value['landmark'] ?? '').toString(),
      postalCode: (value['postal_code'] ?? '').toString(),
      isDefault: value['is_default'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        '_id': id,
        'label': label,
        'city': city,
        'address_line1': line1,
        'address_line2': line2,
        'landmark': landmark,
        'postal_code': postalCode,
        'is_default': isDefault,
      };

  String get fullAddress => [
        line2,
        line1,
        landmark,
        city,
        postalCode,
      ].where((e) => e.trim().isNotEmpty).join(', ');
}

class BookingFlowScreen extends StatefulWidget {
  final KaamdarSubService item;

  const BookingFlowScreen({
    super.key,
    required this.item,
  });

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  static const String _addressEndpoint =
      'http://192.168.1.20:4000/api/v1/customer/addresses';

  String _bookingType = 'instant';

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;

  List<BookingAddress> _addresses = [];
  BookingAddress? _selectedAddress;

  bool _loadingAddresses = true;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<Map<String, String>> _headers() async {
    final token = await AuthApiService.getAccessToken();

    if (token == null || token.isEmpty) {
      throw Exception('Please login again.');
    }

    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'accessToken': token,
      'Authorization': 'Bearer $token',
      'x-access-token': token,
    };
  }

  Future<void> _loadAddresses() async {
    try {
      final user = await UserSession.getUser();

      final raw = user['_cached_addresses'] ?? user['addresses'];

      final List<dynamic> list = raw is List
          ? raw
          : raw is Map
              ? [raw]
              : [];

      final addresses = list
          .whereType<Map>()
          .map((e) => BookingAddress.fromJson(e))
          .toList();

      if (!mounted) return;

      setState(() {
        _addresses = addresses;

        for (final address in addresses) {
          if (address.isDefault) {
            _selectedAddress = address;
            break;
          }
        }

        _selectedAddress ??=
            addresses.isNotEmpty ? addresses.first : null;

        _loadingAddresses = false;
      });

      if (addresses.isEmpty) {
        await _fetchAddressesFromApi();
      }
    } catch (e) {
      debugPrint('Address load error: $e');

      if (mounted) {
        setState(() => _loadingAddresses = false);
      }
    }
  }

  Future<void> _fetchAddressesFromApi() async {
    try {
      final response = await http
          .get(
            Uri.parse(_addressEndpoint),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded is! Map ||
          !(decoded['success'] == true ||
              decoded['status'] == true)) {
        throw Exception('Could not load addresses.');
      }

      final data = decoded['data'];

      dynamic rawList;

      if (data is Map) {
        rawList = data['addresses'] ?? data['items'];
      } else {
        rawList = data;
      }

      final list = rawList is List ? rawList : <dynamic>[];

      final addresses = list
          .whereType<Map>()
          .map((e) => BookingAddress.fromJson(e))
          .toList();

      if (!mounted) return;

      setState(() {
        _addresses = addresses;
        _selectedAddress =
            addresses.isNotEmpty ? addresses.first : null;
      });

      await _cacheAddresses();
    } catch (e) {
      debugPrint('Address API error: $e');
    }
  }

  Future<void> _cacheAddresses() async {
    await UserSession.updateUser({
      '_cached_addresses':
          _addresses.map((e) => e.toJson()).toList(),
    });
  }

  Future<void> _addAddress() async {
    final result = await Navigator.push<BookingAddress>(
      context,
      MaterialPageRoute(
        builder: (_) => const BookingAddAddressScreen(),
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      _addresses.add(result);
      _selectedAddress = result;
    });

    await _cacheAddresses();
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );

    if (date != null && mounted) {
      setState(() => _selectedDate = date);
    }
  }

  Future<void> _selectTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (time != null && mounted) {
      setState(() => _selectedTime = time);
    }
  }

  String _price(num value) {
    return value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  String get _dateText {
    if (_selectedDate == null) return 'Select date';

    final d = _selectedDate!;

    return '${d.day}/${d.month}/${d.year}';
  }

  void _continue() {
    if (_selectedAddress == null) {
      _message('Please add or select your service address.');
      return;
    }

    if (_bookingType == 'schedule' &&
        (_selectedDate == null || _selectedTime == null)) {
      _message('Please select date and time.');
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingPreviewScreen(
          item: widget.item,
          address: _selectedAddress!,
          bookingType: _bookingType,
          selectedDate: _selectedDate,
          selectedTime: _selectedTime,
        ),
      ),
    );
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final price = item.priceInRupees;

    return Scaffold(
      backgroundColor: bookingBackground,
      appBar: AppBar(
        title: const Text(
          'Book Your Service',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        foregroundColor: bookingNavy,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _heading('Selected Service'),
          const SizedBox(height: 12),
          _serviceCard(item, price),
          const SizedBox(height: 25),

          _heading('Choose Booking Type'),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _bookingOption(
                  'instant',
                  'Instant Booking',
                  'As soon as possible',
                  Icons.bolt_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _bookingOption(
                  'schedule',
                  'Schedule',
                  'Choose date and time',
                  Icons.calendar_month_rounded,
                ),
              ),
            ],
          ),

          if (_bookingType == 'schedule') ...[
            const SizedBox(height: 22),
            _heading('Select Date & Time'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _dateTimeButton(
                    Icons.calendar_today_rounded,
                    _dateText,
                    _selectDate,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _dateTimeButton(
                    Icons.access_time_rounded,
                    _selectedTime?.format(context) ??
                        'Select time',
                    _selectTime,
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 25),

          Row(
            children: [
              Expanded(child: _heading('Service Address')),
              TextButton.icon(
                onPressed: _addAddress,
                icon: const Icon(Icons.add),
                label: const Text('Add New'),
              ),
            ],
          ),

          if (_loadingAddresses)
            const Padding(
              padding: EdgeInsets.all(25),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else if (_addresses.isEmpty)
            _emptyAddress()
          else
            ..._addresses.map(_addressCard),

          const SizedBox(height: 25),

          _priceCard(price),

          const SizedBox(height: 20),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: _loadingAddresses ? null : _continue,
              style: FilledButton.styleFrom(
                backgroundColor: bookingOrange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: const Text(
                'Continue to Preview',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heading(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: bookingNavy,
      ),
    );
  }

  Widget _serviceCard(KaamdarSubService item, num price) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE5EAF0)),
      ),
      child: Row(
        children: [
          Container(
            height: 75,
            width: 75,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FB),
              borderRadius: BorderRadius.circular(13),
            ),
            child: item.imageUrl != null &&
                    item.imageUrl!.isNotEmpty
                ? Image.network(
                    item.imageUrl!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        const Icon(
                      Icons.home_repair_service_rounded,
                      size: 35,
                      color: bookingBlue,
                    ),
                  )
                : const Icon(
                    Icons.home_repair_service_rounded,
                    size: 35,
                    color: bookingBlue,
                  ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: bookingNavy,
                  ),
                ),
                if (item.parentServiceName.isNotEmpty)
                  Text(
                    item.parentServiceName,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.blueGrey,
                    ),
                  ),
                const SizedBox(height: 7),
                Text(
                  price > 0
                      ? '₹${_price(price)}'
                      : 'Price on request',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: bookingBlue,
                  ),
                ),
                if (item.estimatedDurationMinutes > 0)
                  Text(
                    '${item.estimatedDurationMinutes} minutes',
                    style: const TextStyle(fontSize: 11),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingOption(
    String value,
    String title,
    String subtitle,
    IconData icon,
  ) {
    final selected = _bookingType == value;

    return InkWell(
      onTap: () => setState(() => _bookingType = value),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFEAF3FB)
              : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected
                ? bookingBlue
                : const Color(0xFFE2E8F0),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: selected ? bookingBlue : Colors.blueGrey,
              size: 27,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: bookingNavy,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: Colors.blueGrey,
              ),
            ),
            const SizedBox(height: 8),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: selected ? bookingOrange : Colors.blueGrey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateTimeButton(
    IconData icon,
    String title,
    VoidCallback onTap,
  ) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(
        title,
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: bookingBlue,
        padding: const EdgeInsets.symmetric(
          vertical: 15,
          horizontal: 8,
        ),
        side: const BorderSide(color: Color(0xFFD5E0EB)),
      ),
    );
  }

  Widget _addressCard(BookingAddress address) {
    final selected = _selectedAddress == address;

    return InkWell(
      onTap: () => setState(() => _selectedAddress = address),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        margin: const EdgeInsets.only(bottom: 11),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFEAF3FB)
              : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected
                ? bookingBlue
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.location_on_rounded,
              color: bookingBlue,
              size: 25,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    address.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: bookingNavy,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    address.fullAddress,
                    style: const TextStyle(
                      color: Colors.blueGrey,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  if (address.isDefault)
                    const Text(
                      'DEFAULT ADDRESS',
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: selected ? bookingOrange : Colors.blueGrey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyAddress() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.location_off_outlined,
            size: 40,
            color: bookingBlue,
          ),
          const SizedBox(height: 10),
          const Text(
            'No saved address found',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: bookingNavy,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _addAddress,
            icon: const Icon(Icons.add),
            label: const Text('Add Address'),
            style: FilledButton.styleFrom(
              backgroundColor: bookingBlue,
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceCard(num price) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Service Price',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: bookingNavy,
              ),
            ),
          ),
          Text(
            price > 0 ? '₹${_price(price)}' : 'Price on request',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: bookingBlue,
            ),
          ),
        ],
      ),
    );
  }
}

class BookingAddAddressScreen extends StatefulWidget {
  const BookingAddAddressScreen({super.key});

  @override
  State<BookingAddAddressScreen> createState() =>
      _BookingAddAddressScreenState();
}

class _BookingAddAddressScreenState
    extends State<BookingAddAddressScreen> {
  static const String _endpoint =
      'http://192.168.1.20:4000/api/v1/customer/addresses';

  final _formKey = GlobalKey<FormState>();

  final _city = TextEditingController();
  final _line1 = TextEditingController();
  final _line2 = TextEditingController();
  final _landmark = TextEditingController();
  final _pin = TextEditingController();

  String _label = 'HOME';
  bool _saving = false;

  @override
  void dispose() {
    _city.dispose();
    _line1.dispose();
    _line2.dispose();
    _landmark.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_pin.text.trim().length != 6) {
      _showMessage('Enter a valid 6-digit PIN code.');
      return;
    }

    setState(() => _saving = true);

    try {
      final token = await AuthApiService.getAccessToken();

      if (token == null || token.isEmpty) {
        throw Exception('Please login again.');
      }

      final response = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'accessToken': token,
              'Authorization': 'Bearer $token',
              'x-access-token': token,
            },
            body: jsonEncode({
              'label': _label,
              'address_line1': _line1.text.trim(),
              'address_line2': _line2.text.trim(),
              'landmark': _landmark.text.trim(),
              'postal_code': _pin.text.trim(),
              'city': _city.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 30));

      final decoded = jsonDecode(response.body);

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded is! Map ||
          !(decoded['success'] == true ||
              decoded['status'] == true)) {
        throw Exception(
          decoded is Map
              ? (decoded['message'] ?? 'Address save failed').toString()
              : 'Address save failed',
        );
      }

      final data = decoded['data'];

      final raw = data is Map && data['address'] is Map
          ? data['address']
          : data;

      if (raw is! Map || raw['_id'] == null) {
        throw Exception(
          'Server response mein address ID nahi mili.',
        );
      }

      if (!mounted) return;

      Navigator.pop(
        context,
        BookingAddress.fromJson(raw),
      );
    } catch (e) {
      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  Widget _field(
    String title,
    String hint,
    TextEditingController controller, {
    bool optional = false,
    TextInputType? keyboard,
    int? maxLength,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: bookingNavy,
            ),
          ),
          const SizedBox(height: 7),
          TextFormField(
            controller: controller,
            keyboardType: keyboard,
            maxLength: maxLength,
            textCapitalization: TextCapitalization.words,
            validator: (value) {
              if (!optional &&
                  (value == null || value.trim().isEmpty)) {
                return 'Please enter $title';
              }
              return null;
            },
            decoration: InputDecoration(
              counterText: '',
              hintText: hint,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bookingBackground,
      appBar: AppBar(
        title: const Text('Add Service Address'),
        backgroundColor: bookingNavy,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              'Address Type',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: bookingNavy,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: ['HOME', 'OFFICE', 'OTHER']
                  .map(
                    (value) => ChoiceChip(
                      label: Text(value),
                      selected: _label == value,
                      onSelected: (_) {
                        setState(() => _label = value);
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 18),
            _field('City', 'Enter city', _city),
            _field(
              'Full Address / Area',
              'Area, street, locality',
              _line1,
            ),
            _field(
              'House / Flat / Building No.',
              'House or building number',
              _line2,
            ),
            _field(
              'Landmark (optional)',
              'Near market, park etc.',
              _landmark,
              optional: true,
            ),
            _field(
              'Postal Code',
              '6-digit PIN code',
              _pin,
              keyboard: TextInputType.number,
              maxLength: 6,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: bookingOrange,
                ),
                child: _saving
                    ? const CircularProgressIndicator(
                        color: Colors.white,
                      )
                    : const Text(
                        'Save Address',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BookingPreviewScreen extends StatelessWidget {
  final KaamdarSubService item;
  final BookingAddress address;
  final String bookingType;
  final DateTime? selectedDate;
  final TimeOfDay? selectedTime;

  const BookingPreviewScreen({
    super.key,
    required this.item,
    required this.address,
    required this.bookingType,
    required this.selectedDate,
    required this.selectedTime,
  });

  String _price(num value) {
    return value % 1 == 0
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  Widget _heading(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: bookingNavy,
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(children: children),
    );
  }

  Widget _line(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.blueGrey,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13,
                fontWeight:
                    bold ? FontWeight.w800 : FontWeight.w600,
                color: bookingNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final price = item.priceInRupees;
    final scheduled = bookingType == 'schedule';

    return Scaffold(
      backgroundColor: bookingBackground,
      appBar: AppBar(
        title: const Text(
          'Booking Preview',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.white,
        foregroundColor: bookingNavy,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FB),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.fact_check_rounded,
                  color: bookingBlue,
                  size: 30,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Please check your booking details before confirming.',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: bookingNavy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _heading('Service Details'),
          _card([
            _line('Service', item.parentServiceName),
            _line('Sub-service', item.name),
            _line(
              'Duration',
              item.estimatedDurationMinutes > 0
                  ? '${item.estimatedDurationMinutes} minutes'
                  : 'Not specified',
            ),
            _line(
              'Price',
              price > 0 ? '₹${_price(price)}' : 'Price on request',
              bold: true,
            ),
          ]),
          const SizedBox(height: 20),
          _heading('Booking Type'),
          _card([
            _line(
              'Type',
              scheduled ? 'Scheduled Booking' : 'Instant Booking',
            ),
            if (scheduled)
              _line(
                'Date',
                selectedDate == null
                    ? '-'
                    : '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}',
              ),
            if (scheduled)
              _line(
                'Time',
                selectedTime?.format(context) ?? '-',
              ),
          ]),
          const SizedBox(height: 20),
          _heading('Service Address'),
          _card([
            _line('Address Type', address.label),
            _line('Full Address', address.fullAddress),
          ]),
          const SizedBox(height: 20),
          _heading('Payment Summary'),
          _card([
            _line(
              'Service Amount',
              price > 0 ? '₹${_price(price)}' : 'To be confirmed',
            ),
            _line('Additional Charges', 'As applicable'),
            const Divider(height: 22),
            _line(
              'Total',
              price > 0 ? '₹${_price(price)}*' : 'To be confirmed',
              bold: true,
            ),
          ]),
          const SizedBox(height: 10),
          const Text(
            '*Final amount may change if additional charges apply.',
            style: TextStyle(
              fontSize: 11,
              color: Colors.blueGrey,
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Booking API integration is pending.',
                    ),
                  ),
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: bookingOrange,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Confirm Booking',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
