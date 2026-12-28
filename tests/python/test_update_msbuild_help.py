import importlib.util
import unittest
from pathlib import Path


spec = importlib.util.spec_from_file_location(
    "update_msbuild_help", Path(__file__).resolve().parents[2] / "tools" / "update_msbuild_help.py"
)
updater = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updater)


class MSBuildHelpTests(unittest.TestCase):
    def test_merges_documented_properties_and_preserves_values(self):
        reference = """### TargetFramework

Selects the framework.

```xml
<TargetFramework>net10.0</TargetFramework>
```

### ExampleProperty

Enables the example property.

```xml
<ExampleProperty>true</ExampleProperty>
```

## Other category

Unrelated text.

## Items

### PackageReference

An item, not a property.
"""
        original = {"TargetFramework": {"defaultValues": ["net8.0"]}, "Existing": {"description": "Keep"}}
        merged = updater.merge_help(original, reference)
        self.assertEqual(merged["Existing"]["description"], "Keep")
        self.assertIn("net11.0", merged["TargetFramework"]["defaultValues"])
        self.assertEqual(merged["TargetFramework"]["defaultValues"].count("net8.0"), 1)
        self.assertIn("<ExampleProperty>true</ExampleProperty>", merged["ExampleProperty"]["description"])
        self.assertNotIn("Unrelated text", merged["ExampleProperty"]["description"])
        self.assertNotIn("PackageReference", merged)
        self.assertIn("<Nullable>enable</Nullable>", merged["Nullable"]["description"])


if __name__ == "__main__":
    unittest.main()
