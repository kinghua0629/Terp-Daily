# Request to block merging until the build passes

> 能不能写一个一定要编译成功才能merge的逻辑？

(Can you add logic so that merging is only possible once the build succeeds?)

Before this, `main` had no branch protection or rulesets. While the test of pull request 7 was still running, GitHub showed it as BLOCKED right after the rule was added.
