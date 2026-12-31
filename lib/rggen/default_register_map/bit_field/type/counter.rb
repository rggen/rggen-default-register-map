# frozen_string_literal: true

RgGen.define_list_item_feature(:bit_field, :type, :counter) do
  register_map do
    property :n_up, default: 1
    property :n_down, default: 1
    property :upper_wrap_around?, body: -> { @wrap_around in true | :upper_only }
    property :lower_wrap_around?, body: -> { @wrap_around in true | :lower_only }
    property :upper_limit, default: -> { max_upper_limit }
    property :lower_limit, default: 0
    property :use_clear, body: -> { bit_field.reference? || external_clear }
    property :external_clear, default: false

    read_write
    reference use: true, width: 1
    initial_value require: true

    input_pattern [{
      true => truthy_pattern, false => falsey_pattern,
      :upper_only => /upper_only/i, :lower_only => /lower_only/i
    }], match_automatically: false

    build do |_, options|
      parse_options(options)
    end

    verify(:feature) do
      error_condition { @n_up&.zero? && @n_down&.zero? }
      message { 'at least one of n_up and n_down must be positive' }
    end

    verify(:feature) do
      error_condition { @n_up&.negative? }
      message { "n_up must be non negative: #{@n_up}" }
    end

    verify(:feature) do
      error_condition { @n_down&.negative? }
      message { "n_down must be non negative: #{@n_down}" }
    end

    verify(:feature) do
      error_condition { @wrap_around && @upper_limit }
      message do
        "upper_limit is allowed only when both ends saturate: wrap_around #{@wrap_around}"
      end
    end

    verify(:feature) do
      error_condition { @wrap_around && @lower_limit }
      message do
        "lower_limit is allowed only when both ends saturate: wrap_around #{@wrap_around}"
      end
    end

    verify(:component) do
      error_condition { !limit_range.include?(upper_limit) }
      message do
        "upper_limit is out of range: upper_limit #{upper_limit} range #{limit_range}"
      end
    end

    verify(:component) do
      error_condition { !limit_range.include?(lower_limit) }
      message do
        "lower_limit is out of range: lower_limit #{lower_limit} range #{limit_range}"
      end
    end

    verify(:component) do
      error_condition { upper_limit <= lower_limit }
      message do
        "lower_limit must be less than upper_limit: lower_limit #{lower_limit} upper_limit #{upper_limit}"
      end
    end

    verify(:component) do
      check_error do
        range = lower_limit..upper_limit
        collect_initial_values&.each do |initial_value|
          next if range.include?(initial_value)

          error "initial_value is out of count range: initial_value #{initial_value} range #{range}"
        end
      end
    end

    verify(:component) do
      error_condition { bit_field.reference? && (@external_clear in true | false) }
      message { 'use_clear and reference are mutually exclusive' }
    end

    private

    def parse_options(options)
      options.each do |key, value|
        opt_name = to_option_name(key)
        case opt_name
        when :n_up, :n_down, :upper_limit, :lower_limit then parse_int_option(opt_name, value)
        when :wrap_around then parse_wrap_around(value)
        when :use_clear then parse_use_clear(value)
        else error "unknown option is given: #{key.inspect}"
        end
      end
    end

    def to_option_name(key)
      return key unless string?(key) || symbol?(key)

      key.to_sym.downcase
    end

    def parse_int_option(opt_name, value)
      opt_value = to_int(value) { |v| "cannot convert #{v.inspect} into #{opt_name}" }
      instance_variable_set(:"@#{opt_name}", opt_value)
    end

    def parse_wrap_around(value)
      @wrap_around =
        if value in true | false
          value
        elsif (_, result = match_pattern(value))
          result
        else
          error "invalid value for wrap_around option: #{value.inspect}"
        end
    end

    def parse_use_clear(value)
      @external_clear =
        if value in true | false
          value
        elsif (_, result = match_pattern(value)) && (result in true | false)
          result
        else
          error "invalid value for use_clear option: #{value.inspect}"
        end
    end

    def max_upper_limit
      2**bit_field.width - 1
    end

    def limit_range
      0..max_upper_limit
    end

    def collect_initial_values
      return unless bit_field.initial_value?

      if bit_field.fixed_initial_value? && bit_field.initial_value_array?
        bit_field.initial_values(flatten: true)
      else
        [bit_field.initial_value]
      end
    end
  end
end
