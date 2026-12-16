# frozen_string_literal: true

require "benchmark/ips"

# benchmark liquid template tokenizing

require 'liquid'

RubyVM::YJIT.enable

TEXT = ("Lorem ipsum dolor sit amet, consectetur adipiscing elit. " * 40).freeze
VARIABLES = ("<li>{{ product.title | escape }}</li>{{ product.price | money }}\n" * 40).freeze
TAGS = ("{% if product.available %}<b>{% else %}<i>{% endif %}\n" * 40).freeze
MIXED = <<~LIQUID
  <h1>{{ page.title }}</h1>
  {% for product in collection.products %}
    <div class="product {% cycle 'odd', 'even' %}">
      <a href="{{ product.url }}">{{ product.title | escape }}</a>
      {% if product.compare_at_price > product.price %}{{ product.price | money }}{% endif %}
    </div>
  {% endfor %}
  {% comment %} a comment with { braces } and % signs {% endcomment %}
LIQUID
MULTIBYTE = ("<p>日本語のテキスト {{ product.title }} Ünïcödé — ✓ {% if a %}ok{% endif %}</p>\n" * 40).freeze

TEMPLATES = {
  "text" => TEXT,
  "variables" => VARIABLES,
  "tags" => TAGS,
  "mixed" => MIXED * 10,
  "multibyte" => MULTIBYTE,
}.freeze

parse_context = Liquid::ParseContext.new

Benchmark.ips do |x|
  x.config(time: 10, warmup: 5)

  TEMPLATES.each do |name, source|
    x.report("Liquid::Tokenizer: #{name}") do
      tokenizer = parse_context.new_tokenizer(source)
      while tokenizer.shift; end
    end
  end
end
