FROM ruby:4.1.0
WORKDIR /dtext

RUN <<EOS
  apt-get update
  apt-get install ragel=6.10-5
EOS

COPY --link dtext_rb.gemspec lib/dtext/version.rb Gemfile Gemfile.lock ./
COPY --link lib/dtext/version.rb lib/dtext/version.rb
RUN bundle install

COPY . .
RUN bin/rake compile

CMD bash
