import 'package:flutter/material.dart';
import '../services/address_api_service.dart';

const Color addressBlue = Color(0xFF1261A0);
const Color addressOrange = Color(0xFFFF7A00);
const Color addressNavy = Color(0xFF0B1F3A);
const Color addressBackground = Color(0xFFF7F9FC);

class SavedAddressesScreen extends StatefulWidget {
  final List<dynamic> addresses;
  const SavedAddressesScreen({super.key, this.addresses = const []});

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  List<CustomerAddress> _items = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final result = await AddressApiService.getCustomerAddresses();
      if (!mounted) return;
      setState(() { _items = result; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = _clean(e); _loading = false; });
    }
  }

  String _clean(Object e) => e.toString().replaceFirst('Exception: ', '');

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _addOrEdit([CustomerAddress? old]) async {
    final saved = await Navigator.push<CustomerAddress>(
      context,
      MaterialPageRoute(builder: (_) => AddAddressScreen(initialAddress: old)),
    );
    if (saved == null || !mounted) return;
    await _load();
  }

  Future<void> _delete(CustomerAddress address) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete address?'),
        content: const Text('Are you sure you want to delete this address?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _busy = true);
    try {
      await AddressApiService.deleteAddress(address.id);
      await _load();
      _message('Address deleted successfully.');
    } catch (e) {
      _message(_clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setDefault(CustomerAddress address) async {
    setState(() => _busy = true);
    try {
      await AddressApiService.setDefaultAddress(address.id);
      await _load();
      _message('Default address updated successfully.');
    } catch (e) {
      _message(_clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _display(CustomerAddress a) => [
    a.line2, a.line1, a.landmark, a.postOffice, a.city, a.postalCode
  ].where((e) => e.trim().isNotEmpty).join(', ');

  Widget _card(CustomerAddress a) => Container(
    margin: const EdgeInsets.only(bottom: 13),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE5EAF0)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.location_on_outlined, color: addressBlue),
        const SizedBox(width: 8),
        Text(a.label, style: const TextStyle(fontWeight: FontWeight.w800, color: addressNavy)),
        if (a.isDefault) ...[
          const SizedBox(width: 8),
          const Chip(
            label: Text('DEFAULT'),
            visualDensity: VisualDensity.compact,
            backgroundColor: Color(0xFFE7F5EC),
          ),
        ],
        const Spacer(),
        IconButton(
          onPressed: _busy ? null : () => _addOrEdit(a),
          icon: const Icon(Icons.edit_outlined, color: addressBlue),
        ),
        IconButton(
          onPressed: _busy ? null : () => _delete(a),
          icon: const Icon(Icons.delete_outline, color: Colors.red),
        ),
      ]),
      Text(_display(a), style: const TextStyle(color: Color(0xFF667085), height: 1.45)),
      if (!a.isDefault)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _busy ? null : () => _setDefault(a),
            child: const Text('Set as default'),
          ),
        ),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: addressBackground,
    appBar: AppBar(
      backgroundColor: addressNavy,
      foregroundColor: Colors.white,
      title: const Text('Saved Addresses', style: TextStyle(fontWeight: FontWeight.w800)),
      actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
    ),
    body: Stack(children: [
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_error != null)
        Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ]),
        ))
      else
        RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              if (_items.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: const Column(children: [
                    Icon(Icons.location_off_outlined, size: 42, color: addressBlue),
                    SizedBox(height: 10),
                    Text('No saved addresses yet. Add your first address.'),
                  ]),
                ),
              ..._items.map(_card),
              const SizedBox(height: 8),
              SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: _busy ? null : () => _addOrEdit(),
                  style: FilledButton.styleFrom(backgroundColor: addressBlue),
                  icon: const Icon(Icons.add),
                  label: const Text('Add New Address'),
                ),
              ),
            ],
          ),
        ),
      if (_busy)
        const Positioned.fill(
          child: ColoredBox(
            color: Color(0x33000000),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
    ]),
  );
}

class AddAddressScreen extends StatefulWidget {
  final CustomerAddress? initialAddress;
  const AddAddressScreen({super.key, this.initialAddress});

  @override
  State<AddAddressScreen> createState() => _AddAddressScreenState();
}

class _AddAddressScreenState extends State<AddAddressScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _house;
  late final TextEditingController _area;
  late final TextEditingController _landmark;
  late final TextEditingController _pin;

  String _label = 'HOME';
  String _city = '';
  List<String> _postOffices = [];
  String? _selectedPostOffice;
  bool _checkingPin = false;
  bool _saving = false;
  bool _pinVerified = false;

  @override
  void initState() {
    super.initState();
    final a = widget.initialAddress;
    _house = TextEditingController(text: a?.line2 ?? '');
    _area = TextEditingController(text: a?.line1 ?? '');
    _landmark = TextEditingController(text: a?.landmark ?? '');
    _pin = TextEditingController(text: a?.postalCode ?? '');
    _label = a?.label.toUpperCase() ?? 'HOME';
    if (a != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookupPin(preferred: a.postOffice);
      });
    }
  }

  @override
  void dispose() {
    _house.dispose();
    _area.dispose();
    _landmark.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  String _clean(Object e) => e.toString().replaceFirst('Exception: ', '');

  Future<void> _lookupPin({String? preferred}) async {
    final pin = _pin.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      _message('Please enter a valid 6-digit PIN code.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _checkingPin = true;
      _pinVerified = false;
      _city = '';
      _postOffices = [];
      _selectedPostOffice = null;
    });
    try {
      final result = await AddressApiService.getPincodeLocation(pin);
      if (!mounted) return;
      final offices = result.postOffices;
      String? selected;
      if (preferred != null && offices.contains(preferred)) {
        selected = preferred;
      } else if (offices.length == 1) {
        selected = offices.first;
      }
      setState(() {
        _city = result.city;
        _postOffices = offices;
        _selectedPostOffice = selected;
        _pinVerified = result.city.isNotEmpty && offices.isNotEmpty;
        _checkingPin = false;
      });
      if (!_pinVerified) _message('City or Post Office data not found for this PIN.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checkingPin = false;
        _pinVerified = false;
        _city = '';
        _postOffices = [];
        _selectedPostOffice = null;
      });
      _message(_clean(e));
    }
  }

  Widget _field(String title, String hint, TextEditingController c, {
    bool optional = false,
    TextInputType keyboard = TextInputType.text,
    int? maxLength,
    Function(String)? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: addressNavy)),
      const SizedBox(height: 7),
      TextFormField(
        controller: c,
        keyboardType: keyboard,
        maxLength: maxLength,
        textCapitalization: TextCapitalization.words,
        onChanged: onChanged,
        validator: (v) => !optional && (v == null || v.trim().isEmpty) ? 'Please enter $title' : null,
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ]),
  );

  Widget _cityField() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('City', style: TextStyle(fontWeight: FontWeight.w700, color: addressNavy)),
      const SizedBox(height: 7),
      TextFormField(
        key: ValueKey(_city),
        initialValue: _city,
        readOnly: true,
        decoration: InputDecoration(
          hintText: 'City appears after PIN verification',
          filled: true,
          fillColor: const Color(0xFFF0F3F7),
          prefixIcon: const Icon(Icons.location_city, color: addressBlue),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    ]),
  );

  Widget _postOfficeField() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Post Office', style: TextStyle(fontWeight: FontWeight.w700, color: addressNavy)),
      const SizedBox(height: 7),
      DropdownButtonFormField<String>(
        value: _postOffices.contains(_selectedPostOffice) ? _selectedPostOffice : null,
        isExpanded: true,
        decoration: InputDecoration(
          hintText: _pinVerified ? 'Select Post Office' : 'Verify PIN code first',
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: _postOffices.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: _pinVerified ? (v) => setState(() => _selectedPostOffice = v) : null,
        validator: (v) => v == null || v.isEmpty ? 'Please select Post Office' : null,
      ),
    ]),
  );

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_pinVerified || _city.isEmpty) {
      _message('Please verify your PIN code first.');
      return;
    }
    if (_selectedPostOffice == null) {
      _message('Please select Post Office.');
      return;
    }

    setState(() => _saving = true);
    try {
      final args = {
        'label': _label,
        'addressLine1': _area.text.trim(),
        'addressLine2': _house.text.trim(),
        'landmark': _landmark.text.trim(),
        'postalCode': _pin.text.trim(),
        'postOffice': _selectedPostOffice!,
      };

      final CustomerAddress saved;
      if (widget.initialAddress == null) {
        saved = await AddressApiService.addAddress(
          label: args['label']!,
          addressLine1: args['addressLine1']!,
          addressLine2: args['addressLine2']!,
          landmark: args['landmark']!,
          postalCode: args['postalCode']!,
          postOffice: args['postOffice']!,
        );
      } else {
        saved = await AddressApiService.updateAddress(
          addressId: widget.initialAddress!.id,
          label: args['label']!,
          addressLine1: args['addressLine1']!,
          addressLine2: args['addressLine2']!,
          landmark: args['landmark']!,
          postalCode: args['postalCode']!,
          postOffice: args['postOffice']!,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, saved);
    } catch (e) {
      _message(_clean(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: addressBackground,
    appBar: AppBar(
      backgroundColor: addressNavy,
      foregroundColor: Colors.white,
      title: Text(widget.initialAddress == null ? 'Add Address' : 'Edit Address'),
    ),
    body: Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        const Text('Address Type', style: TextStyle(fontWeight: FontWeight.w700, color: addressNavy)),
        const SizedBox(height: 10),
        Row(children: ['HOME', 'OFFICE', 'OTHER'].map((v) => Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Center(child: Text(v)),
              selected: _label == v,
              onSelected: (_) => setState(() => _label = v),
              selectedColor: const Color(0xFFD6E5F2),
            ),
          ),
        )).toList()),
        const SizedBox(height: 16),
        _field('House / Flat / Office No.', 'Enter house or office number', _house),
        _field('Area / Street / Locality', 'Enter area, street or locality', _area),
        _field('Landmark', 'Near market, school etc.', _landmark, optional: true),
        const Text('PIN Code', style: TextStyle(fontWeight: FontWeight.w700, color: addressNavy)),
        const SizedBox(height: 7),
        Row(children: [
          Expanded(child: TextFormField(
            controller: _pin,
            keyboardType: TextInputType.number,
            maxLength: 6,
            onChanged: (_) => setState(() {
              _pinVerified = false;
              _city = '';
              _postOffices = [];
              _selectedPostOffice = null;
            }),
            validator: (v) => v == null || !RegExp(r'^\d{6}$').hasMatch(v.trim()) ? 'Enter valid 6-digit PIN' : null,
            decoration: InputDecoration(
              hintText: 'Enter 6-digit PIN',
              counterText: '',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          )),
          const SizedBox(width: 9),
          SizedBox(height: 55, child: FilledButton(
            onPressed: _checkingPin ? null : () => _lookupPin(preferred: widget.initialAddress?.postOffice),
            style: FilledButton.styleFrom(backgroundColor: addressBlue),
            child: _checkingPin
                ? const SizedBox(height: 19, width: 19, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Check'),
          )),
        ]),
        const SizedBox(height: 16),
        _cityField(),
        _postOfficeField(),
        const SizedBox(height: 10),
        SizedBox(height: 52, child: FilledButton(
          onPressed: _saving ? null : _submit,
          style: FilledButton.styleFrom(backgroundColor: addressOrange),
          child: _saving
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : Text(widget.initialAddress == null ? 'Save Address' : 'Update Address'),
        )),
      ]),
    ),
  );
}
