"""Merge Microsoft SDK property documentation into MSBuild Project Tools help.

The input Markdown is Microsoft's dotnet/docs core/project-sdk/msbuild-props.md.
The generated help stays with the locally installed language server.
"""

import argparse
import json
import re
from pathlib import Path


SDK_REFERENCE = "https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props"

COMMON_PROPERTIES = {
    "Nullable": {
        "description": "Controls nullable reference type warnings and annotations. "
        "Use enable for both, disable for neither, warnings for warnings only, or annotations for annotations only."
        "\n\nExample:\n<Nullable>enable</Nullable>"
        "\n\nReference: https://learn.microsoft.com/en-us/dotnet/csharp/language-reference/compiler-options/language#nullable",
        "defaultValues": ["enable", "disable", "warnings", "annotations"],
    },
    "ImplicitUsings": {
        "description": "Controls SDK-generated global using directives; the set depends on the project SDK."
        "\n\nExample:\n<ImplicitUsings>enable</ImplicitUsings>"
        "\n\nReference: https://learn.microsoft.com/en-us/dotnet/core/project-sdk/overview#implicit-using-directives",
        "defaultValues": ["enable", "disable"],
    },
    "PublishSingleFile": {
        "description": "Bundles an application for single-file deployment. Publish for a specific runtime identifier; "
        "additional publish settings control which files are included."
        "\n\nExample:\n<PublishSingleFile>true</PublishSingleFile>"
        "\n\nReference: https://learn.microsoft.com/en-us/dotnet/core/deploying/single-file/overview",
        "defaultValues": ["true", "false"],
    },
}


def sdk_properties(markdown):
    markdown = re.split(r"(?m)^## Items\s*$", markdown, maxsplit=1)[0]
    sections = re.split(r"(?m)^### ([A-Za-z][A-Za-z0-9]*)\s*$", markdown)
    properties = {}
    for name, section in zip(sections[1::2], sections[2::2]):
        section = re.split(r"(?m)^## ", section, maxsplit=1)[0]
        paragraph = re.search(r"(?m)^(?!\s|[>#`\-\[!])([^\n]+(?:\n(?!\s*$)[^\n]+)*)", section)
        if not paragraph:
            continue
        description = paragraph.group(1).replace("\n", " ").strip()
        description = re.sub(r"\[([^]]+)\]\([^)]+\)", r"\1", description)
        description = re.sub(r"<xref:([^>]+)>", r"\1", description)
        examples = re.findall(r"```(?:xml|XML)\s*\n(.*?)\n```", section, re.DOTALL)
        example = next((block.strip() for block in examples if re.search(r"<" + name + r"(?:\s|>)", block)), None)
        if example:
            description += "\n\nExample:\n" + example
        description += "\n\nMicrosoft reference: " + SDK_REFERENCE + "#" + name.lower()
        properties[name] = description
    return properties


def merge_help(help_data, markdown):
    for name, description in sdk_properties(markdown).items():
        help_data.setdefault(name, {})["description"] = description
    for name, metadata in COMMON_PROPERTIES.items():
        help_data.setdefault(name, {}).update(metadata)
    frameworks = help_data.setdefault("TargetFramework", {}).setdefault("defaultValues", [])
    for framework in ("net8.0", "net9.0", "net10.0", "net11.0"):
        if framework not in frameworks:
            frameworks.append(framework)
    help_data["TargetFramework"]["description"] += (
        "\n\nMore examples: <TargetFramework>net8.0</TargetFramework>, "
        "<TargetFramework>net10.0</TargetFramework>, <TargetFramework>net11.0</TargetFramework>. "
        "Building a target requires an SDK that supports it."
    )
    return help_data


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("help", type=Path, help="existing properties.json")
    parser.add_argument("sdk_reference", type=Path, help="Microsoft SDK reference Markdown")
    parser.add_argument("output", type=Path, help="output path (may equal help)")
    args = parser.parse_args()
    help_data = json.loads(args.help.read_text(encoding="utf-8-sig"))
    markdown = args.sdk_reference.read_text(encoding="utf-8-sig")
    if not sdk_properties(markdown):
        parser.error("no SDK properties found; the reference format may have changed")
    output = json.dumps(merge_help(help_data, markdown), ensure_ascii=False, indent=4) + "\n"
    args.output.write_text(output, encoding="utf-8")


if __name__ == "__main__":
    main()
