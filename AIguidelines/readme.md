Turbo Sourdough — AI Guidelines

This directory contains project-specific specifications, technical requirements and development guidelines.

Its purpose is to ensure that every AI assistant and human developer understands the intended direction of Turbo Sourdough before modifying or implementing its systems.

1. Documentation Hierarchy

Documentation has three primary levels:

- "../ARCHITECTURE.md" — The main project vision, architectural philosophy, technical direction and established design principles.
- "TASK_*.md" — Individual feature specifications describing intended functionality, technical requirements and expected behaviour.
- Source code — The actual implementation. Documentation describes intentions; source code determines what currently exists.

Always consult the relevant documentation before making significant changes.

2. Working Rules

1. Read "../ARCHITECTURE.md" before making architectural decisions.
2. Identify and read relevant "TASK_*.md" documents before implementing features.
3. Treat documented requirements as intentional design decisions, not optional suggestions.
4. Do not invent, replace or simplify established functionality without discussing it first.
5. Do not introduce architectural changes merely because an alternative is easier to implement.
6. If a requirement conflicts with existing code, identify and explain the conflict before modifying anything.
7. If specifications are ambiguous or incomplete, ask for clarification rather than making significant assumptions.
8. Preserve existing functionality unless the requested task explicitly requires changing it.
9. Avoid unnecessary abstractions, dependencies and complexity.
10. Explain significant technical decisions and their consequences.

3. Development Philosophy

Turbo Sourdough is a long-term, content-rich 2D game project built with Lua and LÖVE2D.

Development priorities:

- Performance and efficient resource management.
- Modular and maintainable architecture.
- Data-driven design.
- Clear separation between data, systems, objects and core functionality.
- Reusability without unnecessary abstraction.
- Predictable and understandable code.
- Scalability for future gameplay systems and content.

Do not sacrifice established architectural principles for short-term convenience.

4. Implementation Discipline

Before implementing a feature:

- Understand the existing architecture.
- Inspect relevant source files.
- Identify dependencies and affected systems.
- Compare the current implementation with the corresponding specification.
- Explain the proposed approach when architectural decisions are involved.

During implementation:

- Modify only what is necessary.
- Avoid unrelated refactoring.
- Follow existing naming conventions and code organization.
- Do not duplicate existing functionality.
- Keep performance implications in mind.

After implementation:

- Explain what changed.
- Identify modified files.
- Report deviations from specifications.
- Identify remaining limitations or unfinished work.

5. Documentation Maintenance

Documentation must remain consistent with the project's actual direction.

- Do not silently rewrite established specifications.
- Do not treat temporary implementation details as permanent architectural decisions.
- Update relevant TASK documents when requirements intentionally change.
- Update "ARCHITECTURE.md" when project-wide principles or architectural decisions change.
- Keep each decision documented in one authoritative location.
- Avoid unnecessary duplication between documents.

When a new feature requires a specification, create a corresponding "TASK_*.md" document.

6. General Principle

Understand the intended result before proposing an implementation.

The developer owns the project vision and architectural decisions. AI assistants are development partners responsible for helping achieve that vision, identifying technical problems and explaining possible improvements.

Technical convenience must not override established project requirements.
