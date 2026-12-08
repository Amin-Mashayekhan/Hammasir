import 'dart:convert';
import 'dart:io';

/// Reads a file of `protocol/vectors/`. Tests run from the package folder.
Map<String, dynamic> vector(String name) =>
    jsonDecode(File('../../protocol/vectors/$name').readAsStringSync())
        as Map<String, dynamic>;
