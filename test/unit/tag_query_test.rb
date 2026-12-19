# frozen_string_literal: true

require("test_helper")

class TagQueryTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
  end

  should("scan a query") do
    assert_equal(%w[aaa bbb], TagQuery.scan("aaa bbb"))
    assert_equal(%w[~AAa -BBB* -bbb*], TagQuery.scan("~AAa -BBB* -bbb*"))
    assert_equal(['test:"with spaces"', "aaa", "def"], TagQuery.scan('aaa test:"with spaces" def'))
  end

  should("not strip out valid characters when scanning") do
    assert_equal(%w[aaa bbb], TagQuery.scan("aaa bbb"))
    assert_equal(%w[favgroup:yondemasu_yo,_azazel-san. pool:ichigo_100%], TagQuery.scan("favgroup:yondemasu_yo,_azazel-san. pool:ichigo_100%"))
  end

  should("parse a query") do
    create(:tag, name: "acb", post_count: 1)

    assert_equal(["abc"], TagQuery.new("md5:abc", @user)[:md5])
    assert_equal([[:between, 1, 2]], TagQuery.new("id:1..2", @user)[:post_id])
    assert_equal([[:gt, 2]], TagQuery.new("id:>2", @user)[:post_id])
    assert_equal([[:lt, 3]], TagQuery.new("id:<3", @user)[:post_id])
    assert_equal([[:lt, 3]], TagQuery.new("ID:<3", @user)[:post_id])
    assert_equal(["acb"], TagQuery.new("a*b", @user)[:tags][:should])
  end

  should("allow multiple types for a metatag in a single query") do
    query = TagQuery.new("id:1 -id:2 ~id:3 id:4 -id:5 ~id:6", @user)

    assert_equal([[:eq, 1], [:eq, 4]], query[:post_id])
    assert_equal([[:eq, 2], [:eq, 5]], query[:post_id_must_not])
    assert_equal([[:eq, 3], [:eq, 6]], query[:post_id_should])
  end

  should("fail for more than 40 tags") do
    assert_raise(TagQuery::CountExceededError) do
      TagQuery.new("rating:s width:10 height:10 user:bob #{[*'aa'..'zz'].join(' ')}", @user)
    end
  end

  context("anonymous_hard_tag_limit") do
    should("reject an anonymous query over the limit before parsing it") do
      stub_admin_config(:anonymous_hard_tag_limit, 2)
      TagQuery.any_instance.expects(:parse_query).never

      assert_raise(TagQuery::CountExceededError) do
        TagQuery.new("a b c", User.anonymous)
      end
    end

    should("not affect logged-in users") do
      stub_admin_config(:anonymous_hard_tag_limit, 2)

      assert_nothing_raised do
        TagQuery.new("a b c", @user)
      end
    end

    should("not reject an anonymous query at or under the limit") do
      stub_admin_config(:anonymous_hard_tag_limit, 2)

      assert_nothing_raised do
        TagQuery.new("a b", User.anonymous)
      end
    end
  end

  context("anonymous_negated_tag_limit") do
    should("reject an anonymous query excluding too many tags") do
      stub_admin_config(:anonymous_negated_tag_limit, 1)

      error = assert_raise(TagQuery::CountExceededError) do
        TagQuery.new("a -b -c", User.anonymous)
      end
      assert_equal("You can only exclude 1 tag.", error.message)
    end

    should("allow queries at the limit, and logged in users") do
      stub_admin_config(:anonymous_negated_tag_limit, 1)

      assert_nothing_raised do
        TagQuery.new("a -b", User.anonymous)
        TagQuery.new("a -b -c", @user)
      end
    end

    should("not count the terms the app adds") do
      stub_admin_config(:anonymous_negated_tag_limit, 1)
      stub_admin_config(:anonymous_hard_tag_limit, 2)

      assert_nothing_raised { TagQuery.new("a -b -status:deleted rating:s", User.anonymous) }
    end

    should("be unlimited by default") do
      assert_nothing_raised { TagQuery.new("-a -b -c -d -e", User.anonymous) }
    end
  end

  context("anonymous_restricted_search_terms") do
    setup do
      stub_admin_config(:anonymous_restricted_search_terms, "user fav")
    end

    should("reject an anonymous query using a restricted term") do
      error = assert_raise(TagQuery::TermNotAllowedError) do
        TagQuery.new("a user:bob", User.anonymous)
      end
      assert_equal("you cannot use the term: user:bob", error.message)
    end

    should("list every restricted term used") do
      error = assert_raise(TagQuery::TermNotAllowedError) do
        TagQuery.new("user:bob a fav:alice", User.anonymous)
      end
      assert_equal("you cannot use the terms: user:bob, fav:alice", error.message)
    end

    should("reject negated and optional restricted terms") do
      assert_raise(TagQuery::TermNotAllowedError) { TagQuery.new("-user:bob", User.anonymous) }
      assert_raise(TagQuery::TermNotAllowedError) { TagQuery.new("~user:bob", User.anonymous) }
    end

    should("reject restricted terms regardless of case") do
      assert_raise(TagQuery::TermNotAllowedError) { TagQuery.new("USER:bob", User.anonymous) }
    end

    should("reject restricted terms inside a group") do
      assert_raise(TagQuery::TermNotAllowedError) { TagQuery.new("a ( b user:bob )", User.anonymous) }
    end

    should("allow terms that aren't restricted") do
      assert_nothing_raised do
        TagQuery.new("a id:1 username:bob user", User.anonymous)
      end
    end

    should("treat restricted terms literally") do
      stub_admin_config(:anonymous_restricted_search_terms, "u.er")

      assert_nothing_raised { TagQuery.new("user:bob", User.anonymous) }
      assert_raise(TagQuery::TermNotAllowedError) { TagQuery.new("u.er:bob", User.anonymous) }
    end

    should("not affect logged-in users") do
      assert_nothing_raised do
        TagQuery.new("user:bob fav:alice", @user)
      end
    end

    should("allow everything when blank") do
      stub_admin_config(:anonymous_restricted_search_terms, "")

      assert_nothing_raised do
        TagQuery.new("user:bob fav:alice", User.anonymous)
      end
    end
  end

  context("me as a user") do
    should("be the searching user") do
      assert_equal([@user.id], TagQuery.new("user:me", @user)[:uploader_ids])
      assert_equal([@user.id], TagQuery.new("-deletedby:Me", @user)[:deleter_must_not])
      assert_equal([@user.id], TagQuery.new("fav:me", @user)[:fav_ids])
      assert_equal([@user.id], TagQuery.new("noter:me", @user)[:noter_ids])
    end

    should("let moderators search their own votes") do
      moderator = create(:moderator_user)

      assert_equal([moderator.id], TagQuery.new("upvote:me", moderator)[:upvote])
    end

    should("not match anything for anonymous users") do
      assert_equal([-1], TagQuery.new("user:me", User.anonymous)[:uploader_ids])
      assert_equal([0], TagQuery.new("fav:me", User.anonymous)[:fav_ids])
    end

    should("be found in queries") do
      assert(TagQuery.has_me?("aaa -user:me"))
      assert(TagQuery.has_me?("aaa ( fav:\"ME\" )"))
      assert_not(TagQuery.has_me?("aaa user:meow me"))
    end
  end

  context("vote metatags") do
    should("have aliases") do
      moderator = create(:moderator_user)

      %w[upvote votedup upvoted voteup].each { |name| assert_equal([@user.id], TagQuery.new("#{name}:#{@user.name}", moderator)[:upvote], name) }
      %w[downvote voteddown downvoted votedown].each { |name| assert_equal([@user.id], TagQuery.new("#{name}:#{@user.name}", moderator)[:downvote], name) }
      %w[voted vote].each { |name| assert_equal([@user.id], TagQuery.new("-#{name}:#{@user.name}", moderator)[:voted_must_not], name) }
    end

    should("be counted separately for each user") do
      assert_includes(TagQuery::UNIQUE_METATAGS, "vote")
      assert_includes(TagQuery::UNIQUE_METATAGS, "voteup")
    end
  end

  context("wildcard tags") do
    should("skip tags with no posts") do
      create(:tag, name: "wolf_ears", post_count: 2)
      create(:tag, name: "wolf_tail", post_count: 0)

      assert_equal(["wolf_ears"], TagQuery.new("wolf*", @user)[:tags][:should])
    end

    should("use ~~not_found~~ when every match is empty") do
      create(:tag, name: "empty_tag_a", post_count: 0)

      assert_equal(["~~not_found~~"], TagQuery.new("empty_tag_*", @user)[:tags][:should])
    end

    should("not resolve empty alias antecedents to their consequents") do
      create(:tag, name: "christmas", post_count: 100)
      create(:tag, name: "christmas_2024", post_count: 0)
      create(:tag, name: "pride_2024", post_count: 5)
      create(:tag_alias, antecedent_name: "christmas_2024", consequent_name: "christmas")

      assert_equal(["pride_2024"], TagQuery.new("*_2024", @user)[:tags][:should])
      assert_equal(["pride_2024"], TagQuery.new("-*_2024", @user)[:tags][:must_not])
    end
  end

  context("{} character group syntax") do
    should("keep a {} block as one token when scanning") do
      assert_equal(["{a b c}"], TagQuery.scan("{a b c}"))
      assert_equal(["-{a b c}"], TagQuery.scan("-{a b c}"))
    end

    should("parse {a b c} into a must tag_groups entry") do
      query = TagQuery.new("{fluffy_(oc) blue_eyes}", @user)

      assert_equal([%w[fluffy_(oc) blue_eyes]], query[:tag_groups][:must])
      assert_equal([], query[:tag_groups][:must_not])
    end

    should("only need the tags to be on the same post when character groups are disabled") do
      stub_admin_config(:enable_character_groups, false)

      query = TagQuery.new("{aaa bbb} -{ccc ddd}", @user)

      assert_equal(4, query.tag_count)
      assert_equal({ must: [], must_not: [] }, query[:tag_groups])
      assert_equal(%w[aaa bbb], query[:groups][:must].first[:tags][:must])
      assert_equal(%w[ccc ddd], query[:groups][:must_not].first[:tags][:must])
    end

    should("parse -{a b c} into a must_not tag_groups entry") do
      query = TagQuery.new("-{fluffy_(oc) blue_eyes}", @user)

      assert_equal([%w[fluffy_(oc) blue_eyes]], query[:tag_groups][:must_not])
      assert_equal([], query[:tag_groups][:must])
    end

    should("leave bare tags in the query untouched by a {} group") do
      query = TagQuery.new("solo {fluffy_(oc) blue_eyes} duo", @user)

      assert_equal(%w[solo duo], query[:tags][:must])
      assert_equal([%w[fluffy_(oc) blue_eyes]], query[:tag_groups][:must])
    end

    should("support multiple {} groups in one query") do
      query = TagQuery.new("{a b} {c d}", @user)

      assert_equal([%w[a b], %w[c d]], query[:tag_groups][:must])
    end

    should("resolve aliases within a {} group") do
      create(:tag_alias, antecedent_name: "old_name", consequent_name: "new_name")
      query = TagQuery.new("{fluffy_(oc) old_name}", @user)

      assert_equal([%w[fluffy_(oc) new_name]], query[:tag_groups][:must])
    end

    should("count each tag inside a {} group toward the tag query limit") do
      assert_raise(TagQuery::CountExceededError) do
        TagQuery.new("{#{[*'aa'..'zz'].join(' ')}}", @user)
      end
    end
  end

  context("repeated metatags") do
    # identical terms are already dropped by scan, these are different terms with the same value
    should("only add each value once") do
      query = TagQuery.new("rating:s rating:safe -rating:e -rating:explicit ~rating:q ~rating:questionable source:a** source:a*", @user)

      assert_equal(["s"], query[:rating])
      assert_equal(["e"], query[:rating_must_not])
      assert_equal(["q"], query[:rating_should])
      assert_equal(["a*"], query[:sources])
    end
  end

  context("() tag group syntax") do
    should("keep a () block as one token when scanning, prefix included") do
      assert_equal(["( a b c )"], TagQuery.scan("( a b c )"))
      assert_equal(["-( a b c )"], TagQuery.scan("-( a b c )"))
      assert_equal(["~( a b c )"], TagQuery.scan("~( a b c )"))
    end

    should("keep a () block as one token regardless of inner spacing") do
      assert_equal(["(a b c)"], TagQuery.scan("(a b c)"))
      assert_equal(["-(a b c)"], TagQuery.scan("-(a b c)"))
    end

    should("keep a nested () block intact as one token") do
      assert_equal(["( a ~( b c ) )"], TagQuery.scan("( a ~( b c ) )"))
    end

    should("not mistake a tag's own literal parentheses for a group") do
      assert_equal(["fluffy_(oc)"], TagQuery.scan("fluffy_(oc)"))
      assert_equal(["fluffy_(oc)"], TagQuery.new("fluffy_(oc)", @user)[:tags][:must])
    end

    should("not mistake a tag's own literal parentheses for a group's closing paren when it appears inside a real group") do
      query = TagQuery.new("( solo fluffy_(oc) duo )", @user)

      assert_equal(%w[solo fluffy_(oc) duo], query[:groups][:must].first[:tags][:must])
    end

    should("not require whitespace just inside the parens to be recognized as a group") do
      query = TagQuery.new("(solo duo)", @user)

      assert_equal(%w[solo duo], query[:groups][:must].first[:tags][:must])
    end

    should("parse ( a b ) into a must groups entry") do
      query = TagQuery.new("( solo duo )", @user)

      assert_equal(1, query[:groups][:must].size)
      assert_equal(%w[solo duo], query[:groups][:must].first[:tags][:must])
      assert_empty(query[:groups][:must_not])
      assert_empty(query[:groups][:should])
    end

    should("parse -( a b ) into a must_not groups entry") do
      query = TagQuery.new("-( solo duo )", @user)

      assert_equal(%w[solo duo], query[:groups][:must_not].first[:tags][:must])
      assert_empty(query[:groups][:must])
    end

    should("parse ~( a b ) into a should groups entry") do
      query = TagQuery.new("~( solo duo )", @user)

      assert_equal(%w[solo duo], query[:groups][:should].first[:tags][:must])
      assert_empty(query[:groups][:must])
    end

    should("leave bare tags in the query untouched by a () group") do
      query = TagQuery.new("aaa ( solo duo ) bbb", @user)

      assert_equal(%w[aaa bbb], query[:tags][:must])
      assert_equal(1, query[:groups][:must].size)
    end

    should("keep a quoted metatag value inside a () group instead of pulling it out to the top level") do
      query = TagQuery.new(%(( parent:any source:"my source" solo )), @user)

      subquery = query[:groups][:must].first

      assert_equal(["solo"], subquery[:tags][:must])
      assert_equal("any", subquery[:parent])
      assert_equal(["my source*"], subquery[:sources])
      assert_empty(query[:tags][:must])
    end

    should("not let a quoted metatag's own parens be mistaken for a group boundary") do
      query = TagQuery.new(%(description:"a (b) c" solo), @user)

      assert_equal(["a (b) c"], query[:description])
      assert_equal(["solo"], query[:tags][:must])
      assert_empty(query[:groups][:must])
    end

    should("support multiple () groups in one query") do
      query = TagQuery.new("( a b ) -( c d )", @user)

      assert_equal(%w[a b], query[:groups][:must].first[:tags][:must])
      assert_equal(%w[c d], query[:groups][:must_not].first[:tags][:must])
    end

    should("allow metatags inside a () group") do
      query = TagQuery.new("( rating:s solo )", @user)

      subquery = query[:groups][:must].first

      assert_equal(["s"], subquery[:rating])
      assert_equal(["solo"], subquery[:tags][:must])
    end

    should("allow -/~ tags inside a () group") do
      query = TagQuery.new("( solo -duo ~trio )", @user)

      subquery = query[:groups][:must].first

      assert_equal(["solo"], subquery[:tags][:must])
      assert_equal(["duo"], subquery[:tags][:must_not])
      assert_equal(["trio"], subquery[:tags][:should])
    end

    should("resolve aliases within a () group") do
      create(:tag_alias, antecedent_name: "old_name", consequent_name: "new_name")
      query = TagQuery.new("( old_name )", @user)

      assert_equal(["new_name"], query[:groups][:must].first[:tags][:must])
    end

    should("support arbitrarily nested () groups") do
      query = TagQuery.new("( a ~( b c ) )", @user)

      outer = query[:groups][:must].first

      assert_equal(["a"], outer[:tags][:must])
      inner = outer[:groups][:should].first

      assert_equal(%w[b c], inner[:tags][:must])
    end

    should("count each tag inside a () group toward the tag query limit") do
      assert_raise(TagQuery::CountExceededError) do
        TagQuery.new("( #{[*'aa'..'zz'].join(' ')} )", @user)
      end
    end

    should("reject nesting () groups deeper than the depth limit") do
      nested = "z"
      (TagQuery::GROUP_DEPTH_LIMIT + 1).times { |i| nested = "( tag#{i} #{nested} )" }

      assert_raise(TagQuery::CountExceededError) do
        TagQuery.new(nested, @user)
      end
    end

    should("allow nesting () groups up to the depth limit") do
      nested = "z"
      TagQuery::GROUP_DEPTH_LIMIT.times { |i| nested = "( tag#{i} #{nested} )" }

      assert_nothing_raised do
        TagQuery.new(nested, @user)
      end
    end

    should("reject deep unclosed nesting before running the group regex") do
      assert_raise(TagQuery::CountExceededError) do
        TagQuery.new("( " * 5000, @user)
      end
    end

    should("scan deep nesting without the group regex") do
      assert_equal(["(", "a", "b)"], TagQuery.scan("( ( ( ( ( a b)"))
      assert_nothing_raised { TagQuery.scan("-( " * 8000) }
      assert_nothing_raised { TagQuery.scan("( ( a ) " * 2000) }
    end

    should("not backtrack through an unclosed group of quoted metatags") do
      assert_nothing_raised { TagQuery.scan("( #{'a:"b" ' * 3000}") }
      assert_nothing_raised { TagQuery.scan("( #{'a:"b ' * 3000}") }
    end

    should("count group depth the same way the group regex does") do
      assert_not(TagQuery.group_depth_exceeded?("( a ( b ( c ) ) )"))
      assert_not(TagQuery.group_depth_exceeded?("( a ) ( b ) ( c ) ( d ) ( e )"))
      assert_not(TagQuery.group_depth_exceeded?("( x_(a) ( y_(b) ( z_(c) ) ) )"))
      assert_not(TagQuery.group_depth_exceeded?('( ( ( description:"( ( (" ) ) )'))
      assert(TagQuery.group_depth_exceeded?("( a ( b ( c ( d ) ) ) )"))
      assert(TagQuery.group_depth_exceeded?("( ( ( x_(a) ( d"))
      assert_not(TagQuery.group_depth_exceeded?("( ( a)) ( ( b"))
    end
  end
end
