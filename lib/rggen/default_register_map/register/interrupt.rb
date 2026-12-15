# frozen_string_literal: true

RgGen.define_simple_feature(:register, :interrupt) do
  register_map do
    property :interrupts

    define_struct :interrupt_entry, [:name, :sources, :source_bits] do
      def initialize(name, sources)
        super(name, sources, calc_source_bits(sources))
      end

      private

      def calc_source_bits(sources)
        sources.inject(0) { |bits, source| bits | source.bit_map }
      end
    end

    input_pattern /(?:#{variable_name}:#{variable_name}(?:,#{variable_name})*$\n?)+/, match_automatically: false

    build do |value|
      @value =
        if hash?(value)
          value
        elsif (result = parse_string_input(value))
          result
        else
          error "illegal input value for interrupt specification: #{value.inspect}"
        end
    end

    post_build do
      @interrupts = build_interrupt_entries
    end

    printable(:interrupt) do
      @interrupts&.map do |entry|
        source_names = entry.sources.map(&:name)
        "#{entry.name}: #{source_names.join(' ')}"
      end
    end

    private

    def parse_string_input(value)
      match_data, = string?(value) && match_pattern(value)
      return unless match_data

      match_data[0].each_line(chomp: true).map do |entry|
        parse_string_entry(entry)
      end
    end

    def parse_string_entry(entry)
      name, list = entry.split(':')
      [name, list.split(',')]
    end

    def build_interrupt_entries
      error 'interrupt cannot be specified for register without bit fields' if @value && register.bit_fields.empty?

      @value&.each_with_object([]) do |(name, sources), entries|
        entries << interrupt_entry.new(to_irq_name(name, entries), lookup_sources(sources))
      end
    end

    def to_irq_name(name, entries)
      error "illegal input value for interrupt name: #{name.inspect}" unless variable_name?(name)
      error "duplicated interrupt name: #{name}" if duplicated_irq_name?(name, entries)

      name.to_sym
    end

    def duplicated_irq_name?(name, entries)
      return true if register.bit_fields.any? { |f| match_name?(f, name) }
      return true if entries.any? { |e| match_name?(e, name) }

      false
    end

    def lookup_sources(sources)
      error "illegal input value for interrupt sources: #{sources.inspect}" unless array?(sources) && !sources.empty?

      sources.each_with_object([]) do |source, fields|
        fields << find_irq_source(source, fields)
      end
    end

    def find_irq_source(source, source_fields)
      error "illegal input value for interrupt source: #{source.inspect}" unless string?(source) || symbol?(source)
      error "duplicated interrupt source: #{source}" if source_fields.any? { |f| match_name?(f, source) }

      field = register.bit_fields.find { |f| match_name?(f, source) }
      return field if field

      error "no such bit field for interrupt source found: #{source}"
    end

    def variable_name?(name)
      (string?(name) || symbol?(name)) && name.match?(/\A#{variable_name}\z/)
    end

    def match_name?(field, source)
      field.name.to_sym == source.to_sym
    end
  end
end
