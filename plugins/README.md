# Plugins

Each folder in here with a `plugin.rb` is loaded as a plugin. Plugins can have their own repositories, add them to `.git/info/exclude` so they don't show up as changes to this one. In Docker, `/app/plugins` can be mounted from the host. `test/plugins/example` is a small plugin that uses everything described here.

```
plugins/stars/
  plugin.rb            required, see below
  app/                 models, controllers, policies, views, jobs, etc.
  app/javascript/      scripts and styles, loaded from index.js
  config/routes.rb     routes, without the Rails.application.routes.draw block
  config/locales/      translations
  config/initializers/ run once on boot
  db/migrate/          migrations
  db/structure.sql     its tables, written when migrating
  db/seeds.rb          run by db:seed, also when testing
  lib/tasks/           rake tasks
  test/                tests and factories
```

## plugin.rb

The name has to match the folder.

```ruby
Fennec::Plugin.define("stars") do
  authors("Someone")
  tables("stars")

  register do
    AdminConfig.define_option("enable_stars", type: :boolean, default: true)
    Feature.define(:stars, models: %w[Star])
  end
end
```

`tables` lists every table the plugin creates, which keeps them out of the core schema files. `register` runs on boot and after code is reloaded.

`title("Star Ratings")` sets the name shown on pages like the admin config, instead of the folder's name ("Stars"). `authors("Someone", "Someone Else")` is required, and is shown on the plugins page at `/admin/plugins` with the optional `version("1.0.0")`.

The names and versions of plugins are sent to Fennec's developers in the anonymous usage reports, unless the site has them turned off. Add `hide_from_usage_reports` to leave the plugin out, like if its name would give away which site it's for. Sites can also leave plugins out with `FENNEC_USAGE_REPORTS_HIDDEN_PLUGINS="stars,moons"`.

Plugins that change another plugin use `depends_on("stars")`, or `load_after("stars")` if they also work without it. Check `Fennec::Plugin.installed?("stars")` before using its classes.

`register` can use:

| Method                                    | Adds                                                        |
|-------------------------------------------|-------------------------------------------------------------|
| `AdminConfig.define_option`               | A setting on the admin config page, `on_change` runs a job  |
| `User::LimitMethods.create_user_throttle` | A limit on how often users can do something                 |
| `Feature.define`                          | A toggle, using the `enable_<name>` setting                 |
| `ModAction.register`                      | A mod action                                                |
| `TicketType.define`                       | Something that can be reported                              |
| `AutomodTarget.define`                    | Something AutoMod can check                                 |
| `PostMetatag.define`                      | A search metatag, posts need to be reindexed after          |
| `PostSearch::Fields.add_text_field`       | An option on the advanced search page                       |
| `SiteMap.section`                         | Links on the site map                                       |
| `ViewSlots.add`                           | A partial in one of the places listed in `ViewSlots::SLOTS` |
| `Maintenance.register`                    | A daily or hourly task                                      |
| `ArchiveImports.define_source`            | A place archive imports can come from, see below            |

Options can also be `type: :per_level`, for a hash of numbers by user level, or `type: :object` for a hash of numbers. `AdminConfig.get_user` gets the number for a user.

Archive imports can come from more places. `ArchiveImports.define_source` adds one, with a `scan` that adds an import's items and an `import` that imports each one with `item.import_file(io, metadata, md5:)` or `item.skip!(reason)`. Its fields go in a partial given as `form:`, named `archive_import[options][name]` and listed in `options:`. `ArchiveImports.add_reader` reads the metadata of files in folders, and `ArchiveImports.after_item` and `ArchiveImports.after_import` run after each item and each import, and the `archive_import_form` and `archive_import_item_columns` slots add to the pages. See `app/logical/archive_imports/built_in.rb`, which uses them for the ones that come with Fennec:

```ruby
ArchiveImports.define_source(:stash, label: "Stash", form: "stashes/import_fields", options: %i[album],
                                     scan: ->(import) { Stash.add_items(import) }, import: ->(item) { Stash.import(item) })
ArchiveImports.add_reader(:exif, before: "e621") { |path, import| Stash.metadata_from_exif(path) }
```

Methods of core classes can be changed with `Post.prepend(StarExtensions::PostMethods)`.

Links and sections on the site map and settings on the config page can be put next to others with `after:` and `before:`. They can be lists, the first one that exists is used, so things from other plugins should be followed by something from core:

```ruby
AdminConfig.define_option("enable_stars", type: :boolean, default: true, category: "Features", after: %w[enable_moons enable_ratings])
SiteMap.section("Posts") { link("Stars", after: "Favorites") { stars_path } }
```

Options for `config.d` and environment variables are added outside of `register`, with `Fennec::Config.config(:star_path) { "stars/" }`.

Jobs with their own schedule are added in an initializer, with `Rails.application.config.good_job.cron[:name] = { ... }`.

Restart the app after adding a plugin or changing `plugin.rb`.

## Choosing which plugins to load

Every plugin in this folder is loaded by default. These environment variables change that, both are lists of folder names separated by commas:

* `FENNEC_ENABLED_PLUGINS="stars,moons"` only loads these
* `FENNEC_ENABLED_PLUGINS="none"` doesn't load any
* `FENNEC_DISABLED_PLUGINS="moons"` loads everything except these, and is ignored if `FENNEC_ENABLED_PLUGINS` is set

The app won't start if a name doesn't exist, or if a plugin needs one that isn't loaded. The data of plugins that aren't loaded is kept. Restart the app after changing them (`docker compose up -d` with Docker), the assets don't need to be rebuilt.

## Migrations

`bin/rails db:migrate` and `bin/rails fixes:migrate_all` also run the migrations of every plugin. Plugins can't change core tables, as that would end up in the core schema files.

A plugin's tables, and the functions their triggers use, are left out of the core `db/structure.sql`. They're written to the plugin's own `db/structure.sql` after migrating or rolling back, and by `bin/rails db:schema:dump`. It's only for reading, the migrations are still what creates the tables.

Fixers can require a plugin migration with `requires_migration!("20261213080000", plugin: "stars")`, which does nothing if the plugin isn't installed. `migrate_all` runs the migrations of plugins and core in order of their version, unless a fixer or another plugin is needed first.

* `bin/rails plugins:list` lists plugins, and if they have pending migrations
* `bin/rails plugins:migrate` only runs the plugin migrations
* `bin/rails "plugins:rollback[stars,1]"` rolls back a plugin's migrations
* `bin/rails plugins:dump` writes each plugin's `db/structure.sql`

## JavaScript and styles

`app/javascript/index.js` is added to the main bundle, anything else has to be imported from it. Code from core is under `src`:

```js
import Utility from "src/javascripts/utility";
import "./stars.scss";
```

```scss
@import "src/styles/plugin"; // themed(), st-radius, window-larger-than, etc.
```

Adding or removing a plugin needs the assets to be rebuilt, as its scripts are part of the bundle even if it's turned off. Plugins can only use packages that are in the main `package.json`.

## Removing a plugin

Run `bin/rails "plugins:uninstall[stars]"` before deleting the folder to drop its tables. **This deletes all of the plugin's data.** To only turn it off, use its setting or `FENNEC_DISABLED_PLUGINS`. It has to be loaded to be uninstalled. The plugins page shows which are turned off, not loaded, or have migrations to run.

Tickets, mod actions, and other records about the plugin's content are kept, and are shown as if the content was deleted.

## API documentation

Actions are added to the documentation at `/api` by putting an `openapi` block before them:

```ruby
openapi("Search Stars") do
  search(Star)
  returns([Star])
end
def index

openapi("Create Star") do
  body(Star, required: %i[post_id])
  returns(Star, status: 201)
  errors(403, 422)
end
def create
```

Paths are from the routes, search params from the model's `query_dsl`, and the rest from its policy and columns. Anything else needs a type, which goes in the block of `search` or `body` with `field(:name, :string)`, or in the model for attributes returned by the API:

```ruby
openapi_schema do
  field(:post_count, :integer)
end
```

Use `Post.openapi_schema { ... }` in `register` for attributes added to core models. Modules with actions need `extend(OpenApi::Documentable)`. See `OpenApi::Operation` for everything the blocks can use.

## Tests

`docker compose run --rm tests plugins/stars/test`

## Limitations

* Plugins can't add gems or JavaScript packages, only use the ones in the main `Gemfile` and `package.json`. Gems that only a plugin uses can have `require: false` there, and be required in its `plugin.rb`
* Plugins can't replace core views
