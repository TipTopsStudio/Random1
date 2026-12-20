# T6 Runtime development

Read IMPLEMENTATION_STATUS.md, ARCHITECTURE.md, KNOWN_ISSUES.md, and TEST_RESULTS.md before continuing. Work inside this Godot project and preserve existing project settings unless the task needs a change.

Use original fixtures under gsc/custom. Keep authorized third-party scripts in their own library root and preserve their source. Reference-only checkouts under third_party are ignored by Godot and excluded from export.

Run build_debug.bat and run_tests.bat after native changes. Run build_release.bat and tools/export_test.ps1 after changes to loading, integration or packaging. Record evidence for compatibility claims in TEST_RESULTS.md. Update documentation/compatibility.json when changing supported features or native APIs.

For every game update, finish by running build_release.bat and tools/export_test.ps1 -OutputDir build/resolution_export. This publishes the tested release to the Windows desktop as CodMashUp-Friends.zip. Check the publication result and report any failure. Keep local debug exports separate.
