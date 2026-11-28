# What does "without Space Age" mean?

Type: grilling
Status: resolved
Blocked by: —

## Question

The mod must work with and without Space Age. In 2.1 Space Age is four mods that need the expansion: `space-age`, `quality`, `elevated-rails` and `recycler`. "Without" can mean:

- (A) no expansion owned — none of the four can run;
- (B) the expansion owned with `space-age` switched off, while `quality`, `elevated-rails` and `recycler` may stay on.

Which must the mod support, and is it verified in both?

## Answer

The user's choice (charting): both. (A) no expansion owned — none of `space-age`, `quality`, `elevated-rails` and `recycler` runs; and (B) the expansion owned with `space-age` off while the other three may stay on. The mod must load and work in either: whatever needs `space-age` or `quality` sits behind feature flags, and the load-test covers both. The load-test is run by the user by hand (see the map's Notes).
