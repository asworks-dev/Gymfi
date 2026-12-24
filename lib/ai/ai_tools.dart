// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

/// The tools GymFi AI can call. One declaration is sent to Gemini and to Groq,
/// so both providers see exactly the same abilities.
///
/// Numbers are plain JSON numbers. Dates are `yyyy-MM-dd`. Food macros are for
/// the stated portion; database results are per 100 g.
class AiToolSpec {
  const AiToolSpec({
    required this.name,
    required this.description,
    required this.parameters,
  });

  final String name;
  final String description;
  final Map<String, dynamic> parameters;

  /// Gemini wants the protobuf enum names (`OBJECT`, `STRING`…) and rejects
  /// an OBJECT schema with an empty `properties` map. Tools that take no
  /// arguments must leave `parameters` out entirely.
  Map<String, dynamic> toGemini() {
    final Map<String, dynamic> schema = _geminiSchema(parameters);
    final Object? props = schema['properties'];
    final bool noArgs = props is Map && props.isEmpty;
    return <String, dynamic>{
      'name': name,
      'description': description,
      if (!noArgs) 'parameters': schema,
    };
  }

  static Map<String, dynamic> _geminiSchema(Map<String, dynamic> source) {
    final Map<String, dynamic> out = <String, dynamic>{};
    for (final MapEntry<String, dynamic> entry in source.entries) {
      final Object? value = entry.value;
      if (entry.key == 'type' && value is String) {
        out[entry.key] = value.toUpperCase();
      } else if (entry.key == 'required' && value is List && value.isEmpty) {
        // An empty required list adds nothing and is safer to omit.
      } else if (value is Map) {
        out[entry.key] = _geminiSchema(Map<String, dynamic>.from(value));
      } else if (value is List) {
        out[entry.key] = <Object?>[
          for (final Object? item in value)
            if (item is Map)
              _geminiSchema(Map<String, dynamic>.from(item))
            else
              item,
        ];
      } else {
        out[entry.key] = value;
      }
    }
    return out;
  }

  /// [compact] is used for Groq, whose free tier allows only about 8,000
  /// tokens per minute. It keeps every tool, name, type, enum and required
  /// field, but drops long parameter prose. Field names and types are never
  /// shortened: Groq must receive valid argument names. Gemini gets the full
  /// schema.
  Map<String, dynamic> toOpenAi({bool compact = false}) => <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{
      'name': name,
      'description': compact ? _short(description, 72) : description,
      'parameters': compact ? _compact(parameters, 0) : parameters,
    },
  };

  static String _short(String value, int max) {
    final String clean = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= max) {
      return clean;
    }
    final int stop = clean.indexOf('. ');
    if (stop > 30 && stop < max) {
      return clean.substring(0, stop + 1);
    }
    return '${clean.substring(0, max)}…';
  }

  /// Drops parameter descriptions below the function level. Property names,
  /// types, enums and `required` lists stay exact, so Groq can still build a
  /// valid call; only prose that repeats the field name is removed.
  static Object? _compact(Object? value, int depth) {
    if (value is List) {
      return value
          .map<Object?>((Object? item) => _compact(item, depth))
          .toList(growable: false);
    }
    if (value is Map) {
      return <String, dynamic>{
        for (final MapEntry<Object?, Object?> entry in value.entries)
          if (entry.key is String &&
              !(entry.key == 'description' && depth >= 2))
            entry.key! as String: _compact(entry.value, depth + 1),
      };
    }
    return value;
  }
}

Map<String, dynamic> _str(String description) => <String, dynamic>{
  'type': 'string',
  'description': description,
};

Map<String, dynamic> _num(String description) => <String, dynamic>{
  'type': 'number',
  'description': description,
};

const Map<String, dynamic> _dateProperty = <String, dynamic>{
  'type': 'string',
  'description': 'Date as yyyy-MM-dd. Omit for today.',
};

const Map<String, dynamic> _macroProperties = <String, dynamic>{
  'calories': <String, dynamic>{'type': 'number'},
  'protein': <String, dynamic>{'type': 'number'},
  'carbs': <String, dynamic>{'type': 'number'},
  'fats': <String, dynamic>{'type': 'number'},
  'sodium': <String, dynamic>{'type': 'number'},
};

final List<AiToolSpec> kAiTools = <AiToolSpec>[
  AiToolSpec(
    name: 'web_search',
    description:
        'Search the public web through a free, keyless index. Use it for '
        'current facts, product information, research, news or anything the '
        'food databases and the app data do not contain. Never use it for the '
        'user’s diary, Vault, recipes or training data. Returned results have '
        'a title, URL and snippet; mention the source in your answer.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'query': _str('A short web search query.'),
      },
      'required': <String>['query'],
    },
  ),
  AiToolSpec(
    name: 'search_food_database',
    description:
        'Search the food databases (USDA, Spoonacular, Open Food Facts), the '
        'user’s Vault and saved recipes. Returns up to 8 foods with macros per '
        '100 g, plus local matches and today’s meals. Use this before logging a '
        'branded or unusual food.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'query': _str('Food name to search for.'),
      },
      'required': <String>['query'],
    },
  ),
  AiToolSpec(
    name: 'lookup_barcode',
    description:
        'Look up a product by its barcode in Open Food Facts and the other '
        'databases. Use this when the user gives a barcode number or asks to '
        'scan a package. The camera scan is a user action; you can read any '
        'barcode digits and return the product, then log it.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'barcode': _str('The digits printed under the barcode.'),
      },
      'required': <String>['barcode'],
    },
  ),
  AiToolSpec(
    name: 'preview_food_log',
    description:
        'Show a meal card with one or more foods and a Log button. This does '
        'not write to the diary. Use it when the user describes foods they ate '
        'but has not yet said to log them. Each item needs its own calories and '
        'macros for the portion.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'items': <String, dynamic>{
          'type': 'array',
          'description': 'Foods ready to log.',
          'items': <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{
              'name': _str('Food name.'),
              ..._macroProperties,
              'amount': _num('Portion amount. Default 1.'),
              'amountType': _str('grams, serving, slice, piece, cup…'),
            },
            'required': <String>['name', 'calories'],
          },
        },
      },
      'required': <String>['items'],
    },
  ),
  AiToolSpec(
    name: 'log_food',
    description:
        'Add one or more foods to the diary right now. Use this only when the '
        'user says to log or add the food. Each item needs its own calories and '
        'macros for the portion you choose. The result contains the new entry '
        'ids, so you can update or delete the same food in a later step.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'items': <String, dynamic>{
          'type': 'array',
          'description': 'Foods to log.',
          'items': <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{
              'name': _str('Food name.'),
              ..._macroProperties,
              'amount': _num('Portion amount. Default 1.'),
              'amountType': _str('grams, serving, slice, piece, cup…'),
            },
            'required': <String>['name', 'calories'],
          },
        },
      },
      'required': <String>['items'],
    },
  ),
  AiToolSpec(
    name: 'list_food_logs',
    description:
        'List the diary entries for a day, with ids for edits. With no date it '
        'returns today, which is the user’s recent meals.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{'date': _dateProperty},
    },
  ),
  AiToolSpec(
    name: 'update_food_log',
    description:
        'Change one diary entry. Get its id from list_food_logs first. Only '
        'send the fields that change.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'id': _str('Diary entry id.'),
        ..._macroProperties,
        'name': _str('New name.'),
        'amount': _num('New amount.'),
        'amountType': _str('New amount type.'),
      },
      'required': <String>['id'],
    },
  ),
  AiToolSpec(
    name: 'delete_food_log',
    description:
        'Remove one diary entry, including a food you logged yourself. Get the '
        'id from list_food_logs or from the log_food result. Ask the user to '
        'confirm before you call this. You always have this tool.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{'id': _str('Diary entry id.')},
      'required': <String>['id'],
    },
  ),
  AiToolSpec(
    name: 'daily_summary',
    description:
        'Calories, protein, carbs, fats and sodium for a day, with the daily '
        'target and the amount left.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{'date': _dateProperty},
    },
  ),
  AiToolSpec(
    name: 'list_vault',
    description:
        'List the foods saved in the user’s private Vault. Use their per-serving '
        'macros when logging them.',
    parameters: const <String, dynamic>{'type': 'object', 'properties': {}},
  ),
  AiToolSpec(
    name: 'add_vault_food',
    description: 'Save a food to the private Vault with macros per serving.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'name': _str('Food name.'),
        ..._macroProperties,
        'serving_grams': _num('Weight of one serving in grams. Default 100.'),
        'serving_unit': _str('What one serving is called, e.g. scoop.'),
      },
      'required': <String>['name', 'calories'],
    },
  ),
  AiToolSpec(
    name: 'update_vault_food',
    description:
        'Edit a Vault food. Get its id from list_vault first. Ask before edits. '
        'You can change the name, serving size, serving name and every macro.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'id': _str('Vault food id.'),
        'name': _str('New name.'),
        ..._macroProperties,
        'serving_grams': _num('New serving weight in grams.'),
        'serving_unit': _str('New serving name.'),
      },
      'required': <String>['id'],
    },
  ),
  AiToolSpec(
    name: 'delete_vault_food',
    description:
        'Remove a Vault food. Ask the user to confirm before you call this.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{'id': _str('Vault food id.')},
      'required': <String>['id'],
    },
  ),
  AiToolSpec(
    name: 'list_recipes',
    description: 'List the recipes saved in the Flavor Vault.',
    parameters: const <String, dynamic>{'type': 'object', 'properties': {}},
  ),
  AiToolSpec(
    name: 'create_recipe',
    description:
        'Create a recipe in the Flavor Vault. Build the ingredient list from '
        'the food database, the Vault, or your own nutrition knowledge. Each '
        'ingredient carries the macros for the amount given.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'name': _str('Recipe name.'),
        'instructions': _str('Short cooking steps.'),
        'ingredients': <String, dynamic>{
          'type': 'array',
          'items': <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{
              'name': _str('Ingredient name.'),
              'amount': _num('Amount.'),
              'amountType': _str('grams, piece, scoop, cup…'),
              ..._macroProperties,
            },
            'required': <String>['name', 'calories'],
          },
        },
      },
      'required': <String>['name', 'ingredients'],
    },
  ),
  AiToolSpec(
    name: 'update_recipe',
    description:
        'Rename a recipe, change its instructions, or replace its ingredient '
        'list. Ask before you edit.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'id': _str('Recipe id from list_recipes.'),
        'name': _str('New name.'),
        'instructions': _str('New instructions.'),
        'ingredients': <String, dynamic>{
          'type': 'array',
          'description': 'New full ingredient list. Omit to keep the old one.',
          'items': <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{
              'name': _str('Ingredient name.'),
              'amount': _num('Amount.'),
              'amountType': _str('grams, piece, scoop, cup…'),
              ..._macroProperties,
            },
            'required': <String>['name', 'calories'],
          },
        },
      },
      'required': <String>['id'],
    },
  ),
  AiToolSpec(
    name: 'delete_recipe',
    description:
        'Remove a recipe from the Flavor Vault. Ask the user to confirm first.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{'id': _str('Recipe id.')},
      'required': <String>['id'],
    },
  ),
  AiToolSpec(
    name: 'log_recipe',
    description:
        'Log a saved recipe to the diary, scaled by servings. Get the id from '
        'list_recipes first.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'id': _str('Recipe id.'),
        'servings': _num('How many servings were eaten. Default 1.'),
      },
      'required': <String>['id'],
    },
  ),
  AiToolSpec(
    name: 'profile_overview',
    description:
        'The user’s goal, targets, weight, training streak, sessions and '
        'volume for the last 7 days. Use it to personalise answers. This is '
        'also how you read the current settings before a change.',
    parameters: const <String, dynamic>{'type': 'object', 'properties': {}},
  ),
  AiToolSpec(
    name: 'update_settings',
    description:
        'Change the user’s name, daily calorie target, daily protein target or '
        'unit. Read the current values with profile_overview first and ask '
        'before changing. Do not use this for diary, Vault or recipe data.',
    parameters: <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'name': _str('New profile name.'),
        'daily_calories': _num('New daily calorie target, 800 to 10000.'),
        'daily_protein': _num('New daily protein target in grams, 20 to 500.'),
        'unit_system': <String, dynamic>{
          'type': 'string',
          'enum': <String>['kg', 'lb'],
          'description': 'New weight unit.',
        },
      },
      'required': <String>[],
    },
  ),
];
