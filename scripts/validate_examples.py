#!/usr/bin/env python3
"""Validate all opt-in examples against shipped Draft 2020-12 schemas.
Run `python -m pip install jsonschema` if the development dependency is missing.
Swift DocumentTests independently exercise Codable decoding and domain validation.
"""
from pathlib import Path
import json,sys
try:
 from jsonschema import Draft202012Validator, FormatChecker
except ImportError:
 sys.exit('Install development dependency: python -m pip install jsonschema')
ROOT=Path(__file__).resolve().parents[1]
SCHEMAS={'mealPlan':'meal-plan','ingredientCatalogue':'ingredient-catalogue','pantry':'pantry','recipes':'recipes','weeklyContext':'weekly-context','backup':'backup','events':'events','photoArchive':'photo-archive','reconciliation':'reconciliation'}
def main():
 failures=[]; count=0
 paths=sorted((ROOT/'examples').rglob('*.json'))+sorted((ROOT/'openMealUITests'/'Fixtures').glob('*.json'))
 for path in paths:
  try:
   data=json.loads(path.read_text(encoding='utf-8-sig'));name=SCHEMAS[data.get('documentType','reconciliation' if 'expectedStates' in data else '')]
   schema=json.loads((ROOT/'schemas'/f'{name}.schema.json').read_text(encoding='utf-8-sig'))
   Draft202012Validator.check_schema(schema)
   errors=sorted(Draft202012Validator(schema,format_checker=FormatChecker()).iter_errors(data),key=lambda e:str(list(e.path)))
   for e in errors:failures.append(f'{path.name} {list(e.path)}: {e.message}')
   count+=1
  except (ValueError,KeyError,OSError) as e:failures.append(f'{path.name}: {e}')
 if failures:
  print('\n'.join(failures));return 1
 print(f'Validated {count} JSON documents (examples and UI fixtures) against {len(SCHEMAS)} schemas; calendar/reference/accounting checks are covered by Swift tests.');return 0
if __name__=='__main__':sys.exit(main())
