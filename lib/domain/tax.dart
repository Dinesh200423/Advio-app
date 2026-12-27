/// What a tax registration number is called, from the name of the tax: GST numbers are GSTINs.
String taxIdName(String taxLabel) {
  final t = taxLabel.trim();
  if (t.isEmpty) return 'Tax number';
  return t.toUpperCase() == 'GST' ? 'GSTIN' : '$t number';
}

/// The usual tax name and rate for a currency, used to pre-fill onboarding.
({String name, double rate}) defaultTaxFor(String currency) => switch (currency) {
  'INR' => (name: 'GST', rate: 18),
  'GBP' => (name: 'VAT', rate: 20),
  'EUR' => (name: 'VAT', rate: 20),
  'AED' => (name: 'VAT', rate: 5),
  _ => (name: 'Sales tax', rate: 0),
};

/// Spaces and case do not matter when typing a tax number.
String cleanTaxId(String v) => v.replaceAll(RegExp(r'\s'), '').toUpperCase();

final _gstin = RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][A-Z\d]Z[A-Z\d]$');

/// Null when fine. Blank is fine (not everyone is registered). A GST number must have the
/// 15-character GSTIN shape; other taxes only get a length check, since formats differ by country.
String? validateTaxId(String? value, {required String taxLabel}) {
  final v = cleanTaxId(value ?? '');
  if (v.isEmpty) return null;
  if (v.length > 30) return 'This number is too long.';
  if (taxLabel.trim().toUpperCase() == 'GST' && !_gstin.hasMatch(v)) {
    return 'A GSTIN has 15 characters, like 33ABCDE1234F1Z5.';
  }
  return null;
}

/// How GST is shown on a bill.
enum TaxMode {
  /// One tax line. Used for non-GST taxes, and for GST when either state is not known.
  single,

  /// Supplier and buyer are in the same state: half the tax is CGST, half is SGST.
  intra,

  /// Different states (or an export): all of it is IGST.
  inter,
}

/// Which way the tax splits. Only GST splits, and only once both states are known.
TaxMode taxModeFor({
  required String taxLabel,
  required String businessState,
  required String placeOfSupply,
}) {
  if (taxLabel.trim().toUpperCase() != 'GST') return TaxMode.single;
  if (businessState.isEmpty || placeOfSupply.isEmpty) return TaxMode.single;
  return businessState == placeOfSupply ? TaxMode.intra : TaxMode.inter;
}

/// The state codes GST uses (the first two digits of a GSTIN).
const gstStates = <String, String>{
  '01': 'Jammu and Kashmir',
  '02': 'Himachal Pradesh',
  '03': 'Punjab',
  '04': 'Chandigarh',
  '05': 'Uttarakhand',
  '06': 'Haryana',
  '07': 'Delhi',
  '08': 'Rajasthan',
  '09': 'Uttar Pradesh',
  '10': 'Bihar',
  '11': 'Sikkim',
  '12': 'Arunachal Pradesh',
  '13': 'Nagaland',
  '14': 'Manipur',
  '15': 'Mizoram',
  '16': 'Tripura',
  '17': 'Meghalaya',
  '18': 'Assam',
  '19': 'West Bengal',
  '20': 'Jharkhand',
  '21': 'Odisha',
  '22': 'Chhattisgarh',
  '23': 'Madhya Pradesh',
  '24': 'Gujarat',
  '26': 'Dadra and Nagar Haveli and Daman and Diu',
  '27': 'Maharashtra',
  '29': 'Karnataka',
  '30': 'Goa',
  '31': 'Lakshadweep',
  '32': 'Kerala',
  '33': 'Tamil Nadu',
  '34': 'Puducherry',
  '35': 'Andaman and Nicobar Islands',
  '36': 'Telangana',
  '37': 'Andhra Pradesh',
  '38': 'Ladakh',
  '97': 'Other territory',
  '96': 'Outside India',
};

String stateLabel(String code) => gstStates.containsKey(code) ? '${gstStates[code]} ($code)' : code;

/// A valid GSTIN begins with its state's code, so typing the GSTIN tells us the state.
String stateFromGstin(String gstin) {
  final v = cleanTaxId(gstin);
  if (validateTaxId(v, taxLabel: 'GST') != null || v.length < 2) return '';
  final code = v.substring(0, 2);
  return gstStates.containsKey(code) ? code : '';
}

/// The code of a state we know, or '' - used to keep stale values out of dropdowns.
String knownState(String code) => gstStates.containsKey(code) ? code : '';

/// HSN (goods) and SAC (services) codes have 4 to 8 digits. Blank is fine.
String? validateHsn(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return null;
  return RegExp(r'^\d{4,8}$').hasMatch(v) ? null : 'An HSN or SAC code has 4 to 8 digits.';
}

/// One plain sentence under the "place of supply" box, saying what the choice does to this bill.
String placeOfSupplyHint({required String businessState, required String placeOfSupply}) {
  if (businessState.isEmpty) {
    return 'First set your own state in Business settings, so the right GST goes on the bill.';
  }
  if (placeOfSupply.isEmpty) {
    return 'Where the customer is. It decides which kind of GST goes on the bill.';
  }
  return businessState == placeOfSupply
      ? 'Same state as you, so this bill shows CGST and SGST.'
      : 'Not your state, so this bill shows IGST.';
}
