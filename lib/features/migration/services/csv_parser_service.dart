import '../models/migration_models.dart';

class ParsedSpreadsheet {
  final List<String> headers;
  final List<List<String>> rows;
  final String detectedDelimiter;

  const ParsedSpreadsheet({
    required this.headers,
    required this.rows,
    required this.detectedDelimiter,
  });

  int get rowCount => rows.length;
  int get columnCount => headers.length;
}

class CsvParserService {
  /// Parses raw CSV or TSV text into structured headers and rows.
  static ParsedSpreadsheet parse(String rawContent) {
    final clean = rawContent.trim();
    if (clean.isEmpty) {
      return const ParsedSpreadsheet(
        headers: [],
        rows: [],
        detectedDelimiter: ',',
      );
    }

    // Detect delimiter by looking at the first non-empty line
    final firstLine = clean.split(RegExp(r'\r?\n')).first;
    String delimiter = ',';
    final tabCount = '\t'.allMatches(firstLine).length;
    final commaCount = ','.allMatches(firstLine).length;
    final semiCount = ';'.allMatches(firstLine).length;

    if (tabCount > commaCount && tabCount >= semiCount) {
      delimiter = '\t';
    } else if (semiCount > commaCount) {
      delimiter = ';';
    }

    final allTokens = _tokenize(clean, delimiter);
    if (allTokens.isEmpty) {
      return ParsedSpreadsheet(headers: [], rows: [], detectedDelimiter: delimiter);
    }

    final headers = allTokens.first.map((h) => h.trim()).toList();
    final dataRows = <List<String>>[];

    for (int i = 1; i < allTokens.length; i++) {
      final row = allTokens[i];
      // Skip entirely empty rows
      if (row.isEmpty || (row.length == 1 && row.first.trim().isEmpty)) {
        continue;
      }

      // Pad or trim row to match header count
      final normalizedRow = List<String>.filled(headers.length, '');
      for (int c = 0; c < headers.length && c < row.length; c++) {
        normalizedRow[c] = row[c].trim();
      }
      dataRows.add(normalizedRow);
    }

    return ParsedSpreadsheet(
      headers: headers,
      rows: dataRows,
      detectedDelimiter: delimiter,
    );
  }

  /// Tokenizes raw string taking quoted fields and delimiters into account
  static List<List<String>> _tokenize(String input, String delimiter) {
    final List<List<String>> lines = [];
    List<String> currentLine = [];
    final StringBuffer currentToken = StringBuffer();
    bool inQuotes = false;
    int i = 0;

    while (i < input.length) {
      final char = input[i];

      if (char == '"') {
        if (inQuotes && i + 1 < input.length && input[i + 1] == '"') {
          // Escaped double quote
          currentToken.write('"');
          i += 2;
          continue;
        } else {
          // Toggle quote state
          inQuotes = !inQuotes;
          i++;
          continue;
        }
      }

      if (!inQuotes) {
        if (char == delimiter) {
          currentLine.add(currentToken.toString());
          currentToken.clear();
          i++;
          continue;
        }

        if (char == '\r') {
          if (i + 1 < input.length && input[i + 1] == '\n') {
            i++;
          }
          currentLine.add(currentToken.toString());
          currentToken.clear();
          lines.add(currentLine);
          currentLine = [];
          i++;
          continue;
        }

        if (char == '\n') {
          currentLine.add(currentToken.toString());
          currentToken.clear();
          lines.add(currentLine);
          currentLine = [];
          i++;
          continue;
        }
      }

      currentToken.write(char);
      i++;
    }

    // Add trailing token and line
    if (currentToken.isNotEmpty || currentLine.isNotEmpty) {
      currentLine.add(currentToken.toString());
      lines.add(currentLine);
    }

    return lines;
  }

  /// Generates sample CSV template string for any given entity type
  static String getTemplateCsv(MigrationEntityType type) {
    switch (type) {
      case MigrationEntityType.products:
        return 'Product Name,Category,Unit,Purchase Price,Selling Price,GST Rate,HSN Code,Opening Quantity,Min Stock\n'
            'Basmati Rice 25kg,Grains,BAG,1850.00,2200.00,5,10063010,10,5\n'
            'Sunflower Oil 1L,Oils,LTR,120.00,145.00,5,15121110,50,15\n'
            'Refined Sugar 1kg,Groceries,KG,38.00,44.00,5,17019990,100,25';

      case MigrationEntityType.customers:
        return 'Customer Name,Phone,Email,GSTIN,Address,State,Credit Limit,Credit Days,Opening Balance,Balance Type\n'
            'Ramesh Supermarket,9876543210,ramesh@example.com,27ABCDE1234F1Z5,Station Road,Maharashtra,50000,15,14650,DR\n'
            'Pooja Departmental,9823012345,pooja@example.com,,Main Bazaar,Maharashtra,25000,30,0,DR';

      case MigrationEntityType.suppliers:
        return 'Supplier Name,Phone,Email,GSTIN,Address,State,Credit Days,Opening Balance,Balance Type\n'
            'Golden Grains Wholesale,9811122233,golden@grains.com,27AABCG1234F1Z9,APMC Market,Maharashtra,30,13850,CR\n'
            'National FMCG Distributors,9822233344,orders@natfmcg.com,,Industrial Area,Maharashtra,15,0,CR';

      case MigrationEntityType.categories:
        return 'Category Name,Description\n'
            'Grains,Rice, wheat, and pulses\n'
            'Oils,Edible cooking oils and ghee\n'
            'Groceries,Daily retail FMCG provisions';

      case MigrationEntityType.accounts:
        return 'Account Name,Account Group,Account Type,Opening Balance,Balance Type\n'
            'HDFC Current Account,Bank Accounts,BANK,50000,DR\n'
            'Electricity & Utility Expense,Indirect Expenses,EXPENSE,0,DR\n'
            'Shop Rent Expense,Indirect Expenses,EXPENSE,0,DR';

      case MigrationEntityType.openingBalances:
        return 'Account Name,Account Code,Debit (₹),Credit (₹)\n'
            'Cash in Hand,CASH,15000,0\n'
            'HDFC Current Account,HDFC,50000,0\n'
            'Sundry Debtors (Customers),DEBTORS,14650,0\n'
            'Sundry Creditors (Suppliers),CREDITORS,0,13850\n'
            'Owner Capital Account,CAPITAL,0,65800';

      case MigrationEntityType.openingStock:
        return 'Product Name,Quantity,Unit Rate (₹),Unit\n'
            'Basmati Rice 25kg,10,1850.00,BAG\n'
            'Sunflower Oil 1L,50,120.00,LTR\n'
            'Refined Sugar 1kg,100,38.00,KG';
    }
  }
}
