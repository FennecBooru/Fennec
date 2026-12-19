### TODOs
| Filename | line # | TODO |
|:------|:------:|:------|
| [app/controllers/uploads_controller.rb](app/controllers/uploads_controller.rb#L16) | 16 | this route has many performance issues and needs to be revised |
| [app/logical/favorite_manager.rb](app/logical/favorite_manager.rb#L53) | 53 | Much better and more intelligent logic can exist for this |
| [app/models/post_event.rb](app/models/post_event.rb#L75) | 75 | We need access control/blocks for associations |
| [app/models/tag_alias.rb](app/models/tag_alias.rb#L153) | 153 | Race condition with indexing jobs here. |
| [app/models/tag_implication.rb](app/models/tag_implication.rb#L197) | 197 | Race condition with indexing jobs here. |
| [app/logical/vote_manager/posts.rb](app/logical/vote_manager/posts.rb#L90) | 90 | this can likely be optimized to just update post ids |
| [app/views/posts/index.html.erb](app/views/posts/index.html.erb#L12) | 12 | Lock off these extra items? |
| [app/views/posts/index.html.erb](app/views/posts/index.html.erb#L22) | 22 | Fix tag array with forced -status:deleted |
| [test/test_helpers/minitest.rb](test/test_helpers/minitest.rb#L5) | 5 | look into refactoring out minitest? |
| [test/unit/post_test.rb](test/unit/post_test.rb#L1594) | 1594 | These don't quite make sense, what should hide deleted posts and what shouldn't? |
| [config/config.rb](config/config.rb#L156) | 156 | appealed posts should be visible, but this makes it far too easy to get the contents of deleted posts at a moments notice |

### XXXs
| Filename | line # | XXX |
|:------|:------:|:------|
| [app/models/post.rb](app/models/post.rb#L1425) | 1425 | This must happen *after* the `is_deleted` flag is set to true (issue #3419). |
| [app/models/tag.rb](app/models/tag.rb#L121) | 121 | Is multi_write worth it here? Normal usage of this will be short put lists and then never touched. |
| [test/test_helpers/minitest.rb](test/test_helpers/minitest.rb#L3) | 3 | Testing modules should not have a say in if we can or cannot use assert_equal with nil |

### FIXMEs
| Filename | line # | FIXME |
|:------|:------:|:------|
| [test/unit/post_test.rb](test/unit/post_test.rb#L1726) | 1726 | This test fails randomly at different assertions |
