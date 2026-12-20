# Test first

Select the evidence for a change in behavior before you change it.

| Current state | Evidence |
| --- | --- |
| A test fails for the defect. | Use it as the failing check. |
| A test expects the wrong behavior. | Correct the expectation first. |
| A test uses so many substitutes that it cannot fail for the defect. | Make it reach the real behavior. |
| No test covers the behavior. | Add the smallest test that does. |
| A test cannot show the result, such as for configuration, style, or generated files. | Record the exception and the check that replaces the test. |

## Order

1. Name the change in the product that should make the test fail.
2. Run the test and see it fail for that reason. A failure from setup,
   syntax, or a missing dependency does not count. A test that you wrote
   but did not run has not failed.
3. Make the smallest change that makes it pass.
4. Run the full required suite, not only the new test.
5. Improve the structure while the tests pass.

Work in thin slices: one test, then its change, then the next test.
Do not write all tests first.

## Test value

Before you add a test, answer these questions:

- Which behavior does it protect?
- Which credible defect makes it fail?
- Why do the existing tests miss that defect?

Imagine two edits. A good test fails when the behavior breaks. It still
passes when the internal structure changes and the behavior stays the
same. Take expected values from a source other than the code under test.
Match the style of nearby tests. No test is better than a test that does
not protect behavior.
