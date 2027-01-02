---
name: pr-class-diagram
description: Generates Mermaid class diagrams of the current code, to help review a PR: one of the changes, and one of the final classes. The scope is all changes against the base branch, both committed and uncommitted (staged, unstaged, untracked). Use when the user asks for a class diagram or a visual overview of a PR, a branch, or the current changes.
argument-hint: "[base-branch]"
---

# PR class diagram

Show which types changed and how they connect, so that a reviewer understands the structure before they read the diff. Do not change the code of the project.

## Steps

1. Run the script from the repository. Give the base branch only if the user gave one.

   ```bash
   bash ~/.claude/skills/pr-class-diagram/changes.sh [base-branch]
   ```

   The script shows the merge base, the commits, the uncommitted files, and the full list of changed files. A `?` marks an untracked file. If the script cannot find the base, ask the user for it.

   If the user gives a PR number, make sure that its branch is the current branch (`gh pr view <number> --json headRefName`). If it is not, ask the user before you check it out.

2. Read the changes. Run the commands from `ROOT`, because the paths are relative to it:
   * Tracked files: `git diff -M <MERGE_BASE> -- <file>`. This includes the committed and the uncommitted changes.
   * Untracked files: read the full file. `git diff` does not show them.
   * Deleted types: `git show <MERGE_BASE>:<file>`.

   Read the current file when the diff does not show the full type declaration. Ignore `review/class-diagram*` and `review/to-html.sh` (the result of an earlier run), generated files, lock files, and files that define no types.

3. Find the types (classes, interfaces, enums, records, structs, traits) and compare the merge base with the working tree. Give each type one status: added, modified, or deleted. A type that has only format or comment changes is not modified.

4. Find the relations. Take them from the code (`extends`, `implements`, fields, constructor parameters, method calls). Do not guess a relation from names.

5. Write two diagrams with the rules below: `Changes` and `Final classes`.

6. Save the result as `review/class-diagram.adoc` (AsciiDoc) in the current directory (the directory where the user started the skill, not `ROOT`). Create the `review` folder if it does not exist. If the file exists, it can contain notes of the user: first rename it to `review/class-diagram-<YYYYMMDD-HHMMSS>.adoc`, and give the user the new name. Never overwrite or delete it. Do not add it to git and do not change `.gitignore`.

   Then copy the HTML script into the same folder. Do not run it and do not write the HTML yourself: the user runs the script, and runs it again after they add notes to the document.

   ```bash
   command cp -f ~/.claude/skills/pr-class-diagram/to-html.sh review/
   ```

7. Answer with the output format below.

If no types changed, tell the user and do not make a diagram. For code without classes (for example Go or Rust modules, or files with only functions), show a module as a class with the `<<module>>` annotation, and its changed functions as members.

## Diagram rules

The rules apply to the `Changes` diagram. The `Final classes` diagram uses the same rules, with the differences in its section.

### Content

* Include all added, modified, and deleted types.
* Include an unchanged type only if a changed type has a direct relation to it and it helps the reader. Show it without members. Do not include types from the standard library.
* In a modified type, show only the members that changed. In an added type, show the public members and the fields that make a relation. In a deleted type, show no members.
* Do not include test classes, unless the PR changes only tests or the user asks for them.
* If there are more than approximately 15 types, make one diagram for each package or feature, and put the most important one first.

### Status

* Set the color of a type with `:::added`, `:::modified`, `:::deleted`, or `:::context`.
* In a modified type, start each member with a marker: `🟢` added, `🟡` signature or behavior changed, `🔴` deleted. Color alone is not sufficient, because Mermaid cannot set the color of one member.
* In an added type, do not use markers.

### Relations

| Syntax | Use |
| --- | --- |
| `Parent <\|-- Child` | Extends |
| `Interface <\|.. Impl` | Implements |
| `Owner *-- Part` | Owns the lifecycle of the part |
| `Holder --> Other` | Has a field of this type |
| `User ..> Other : verb` | Uses it in a method |

* Add a label `: new` or `: removed` to a relation that the changes add or remove between types that existed before.

### Final classes

This diagram shows the code as it is in the working tree, after all the changes. It lets the reader see the result without the history.

* Do not include deleted types, deleted members, or removed relations.
* In added and modified types, show the public members and the fields that make a relation, also if they did not change. Take them from the current file, not from the diff.
* Include the relations that exist now between the types in the diagram, also if they did not change.
* Do not use the markers `🟢`, `🟡`, and `🔴`, or the labels `new` and `removed`.
* Keep the colors `:::added`, `:::modified`, and `:::context`. Do not write the `deleted` `classDef`.

### Syntax that breaks

* Write generics with `~`: `List~String~`. Do not put a comma in `~ ~`: write `Map~String_User~`.
* Use only letters, digits, and `_` in a class identifier. For other names, use a label: `class Outer_Inner["Outer.Inner"]`.
* Do not put `{` or `}` in a member. Leave out default values, annotations, and method bodies.
* Put `<<interface>>`, `<<enumeration>>`, `<<record>>`, or `<<module>>` on the first line in the class body.
* Write each `classDef` on its own line, without a semicolon at the end.

### Example

```mermaid
classDiagram
    direction LR

    class PaymentGateway:::added {
        <<interface>>
        +charge(Order order) Receipt
    }
    class StripeGateway:::added {
        -StripeClient client
        +charge(Order order) Receipt
    }
    class OrderService:::modified {
        🟢 -PaymentGateway gateway
        🟡 +checkout(Order order) Receipt
        🔴 -chargeCard(Card card) void
    }
    class CardProcessor:::deleted
    class Order:::context

    PaymentGateway <|.. StripeGateway
    OrderService --> PaymentGateway : new
    OrderService ..> CardProcessor : removed
    OrderService ..> Order : reads

    classDef added fill:#d4f8d4,stroke:#2da44e,color:#000
    classDef modified fill:#fff3c4,stroke:#bf8700,color:#000
    classDef deleted fill:#ffd7d5,stroke:#cf222e,color:#000,stroke-dasharray:5 5
    classDef context fill:#eeeeee,stroke:#8c959f,color:#000
```

## Check

Before you answer, compare the diagram with the list of changed files: each changed type is in the `Changes` diagram, or you know why it is not. Then make sure that each type, member, and relation in the `Final classes` diagram exists in the current code. If `mmdc` is installed, run it on the diagrams to find syntax errors.

## Output format

Put the same content in the AsciiDoc file and in the answer. Use Markdown only in the answer.

1. Scope, in one line: the branch, the base, the number of commits, and if there are uncommitted changes.
2. `Changes`: the `mermaid` code block, and a legend in one line: green = added, yellow = modified, red = deleted, gray = not changed.
3. `Final classes`: the `mermaid` code block.
4. `Where to look`: a maximum of five bullets about the structure, for example a new dependency between packages, a changed public API, or a deleted type that still has users. Give `file:line` for each. Do not repeat what the diagrams show.
5. `Not in the diagrams`: the changed files that you left out, in groups, for example "3 test files, 1 configuration file".

Use this structure for the AsciiDoc file. In the text, put code in `` `+...+` ``, so that Asciidoctor does not change characters such as `{`, `<<`, or `->`.

```asciidoc
= Class diagram: <branch>

*Scope:* `+<branch>+` against `+<base>+`, <n> commits, <uncommitted changes>

== Changes

[source,mermaid]
----
classDiagram
    ...
----

Legend: green = added, yellow = modified, red = deleted, gray = not changed

== Final classes

[source,mermaid]
----
classDiagram
    ...
----

== Where to look

* <Structure change>: `+<file>:<line>+`

== Not in the diagrams

* <Group of files>
```

After this, give the full path of the AsciiDoc file. A terminal does not show Mermaid diagrams: tell the user to run `review/to-html.sh` and to open `review/class-diagram.html` in a browser. Do not post it to the PR unless the user asks for it.
