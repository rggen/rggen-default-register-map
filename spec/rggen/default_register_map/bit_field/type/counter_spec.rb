# frozen_string_literal: true

RSpec.describe 'bit_field/type/counter' do
  include_context 'clean-up builder'
  include_context 'register map common'

  before(:all) do
    RgGen.enable(:global, [:address_width, :enable_wide_register])
    RgGen.enable(:register_block, [:bus_width])
    RgGen.enable(:register, [:name, :size, :type])
    RgGen.enable(:bit_field, [:name, :bit_assignment, :initial_value, :reference, :type])
    RgGen.enable(:bit_field, :type, [:counter, :rw])
  end

  def create_bit_fields(&block)
    create_register_map { register_block(&block) }.bit_fields
  end

  specify 'ビットフィールド型は:counter' do
    bit_fields = create_bit_fields do
      register do
        name :foo
        bit_field { name :foo; bit_assignment lsb: 0; type :counter; initial_value 0 }
      end
    end
    expect(bit_fields[0]).to have_property(:type, :counter)
  end

  it '揮発性ビットフィールドである' do
    bit_fields = create_bit_fields do
      register do
        name :foo
        bit_field { name :foo; bit_assignment lsb: 0; type :counter; initial_value 0 }
      end
    end
    expect(bit_fields[0]).to have_property(:volatile?, true)
  end

  specify 'アクセス属性は読み書き可' do
    bit_fields = create_bit_fields do
      register do
        name :foo
        bit_field { name :foo; bit_assignment lsb: 0; type :counter; initial_value 0 }
      end
    end
    expect(bit_fields[0]).to match_access(:read_write)
  end

  specify '初期値の指定が必要' do
    expect {
      create_bit_fields do
        register do
          name :foo
          bit_field { name :foo_0; bit_assignment lsb: 0, width: 1; type :counter; initial_value 0 }
          bit_field { name :foo_1; bit_assignment lsb: 1, width: 2; type :counter; initial_value 1 }
        end
      end
    }.not_to raise_error

    expect {
      create_bit_fields do
        register do
          name :foo
          bit_field { name :foo_0; bit_assignment lsb: 0, width: 1; type :counter }
        end
      end
    }.to raise_source_error
  end

  describe 'up/down幅設定' do
    context '未指定の場合' do
      specify 'up/down共に1ビット幅' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type :counter; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:n_up, 1)
        expect(bit_fields[0]).to have_property(:n_down, 1)
      end
    end

    specify 'n_up/n_downでup/down幅を指定する' do
      bit_fields = create_bit_fields do
        register do
          name :foo
          bit_field { name :field_0; bit_assignment width: 2; type [:counter, n_up: 2]; initial_value 0 }
          bit_field { name :field_1; bit_assignment width: 2; type [:counter, n_down: 2]; initial_value 0 }
          bit_field { name :field_2; bit_assignment width: 2; type [:counter, n_up: 2, n_down: 0]; initial_value 0 }
          bit_field { name :field_3; bit_assignment width: 2; type [:counter, n_up: 0, n_down: 2]; initial_value 0 }
        end
      end

      expect(bit_fields[0]).to have_property(:n_up, 2)
      expect(bit_fields[0]).to have_property(:n_down, 1)

      expect(bit_fields[1]).to have_property(:n_up, 1)
      expect(bit_fields[1]).to have_property(:n_down, 2)

      expect(bit_fields[2]).to have_property(:n_up, 2)
      expect(bit_fields[2]).to have_property(:n_down, 0)

      expect(bit_fields[3]).to have_property(:n_up, 0)
      expect(bit_fields[3]).to have_property(:n_down, 2)
    end

    context 'n_up/n_down共に0の場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 2; type [:counter, n_up: 0, n_down: 0]; initial_value 0 }
            end
          end
        }.to raise_source_error 'at least one of n_up and n_down must be positive'
      end
    end

    context 'n_up/n_downが0未満の場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 2; type [:counter, n_up: -1]; initial_value 0 }
            end
          end
        }.to raise_source_error 'n_up must be non negative: -1'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 2; type [:counter, n_down: -1]; initial_value 0 }
            end
          end
        }.to raise_source_error 'n_down must be non negative: -1'
      end
    end

    context 'n_up/n_downが整数に変換できない場合' do
      it 'SourceErrorを起こす' do
        [true, false, 'foo', '0xef_gh', Object.new, [], {}].each do |value|
          expect {
            create_bit_fields do
              register do
                name :foo
                bit_field { name :field_0; bit_assignment width: 3; type [:counter, n_up: value]; initial_value 3 }
              end
            end
          }.to raise_source_error "cannot convert #{value.inspect} into n_up"

          expect {
            create_bit_fields do
              register do
                name :foo
                bit_field { name :field_0; bit_assignment width: 3; type [:counter, n_down: value]; initial_value 3 }
              end
            end
          }.to raise_source_error "cannot convert #{value.inspect} into n_down"
        end
      end
    end
  end

  describe '回り込み設定' do
    context '未指定の場合' do
      specify '上端下端ともに飽和設定' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type :counter; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:upper_wrap_around?, false)
        expect(bit_fields[0]).to have_property(:lower_wrap_around?, false)
      end
    end

    context 'trueが設定された場合' do
      specify '上端下端ともに回り込み設定' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type [:counter, wrap_around: true   ]; initial_value 0 }
            bit_field { name :field_1; bit_assignment width: 2; type [:counter, wrap_around: 'true' ]; initial_value 0 }
            bit_field { name :field_2; bit_assignment width: 2; type [:counter, wrap_around: 'yes'  ]; initial_value 0 }
            bit_field { name :field_3; bit_assignment width: 2; type [:counter, wrap_around: 'on'   ]; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:upper_wrap_around?, true)
        expect(bit_fields[0]).to have_property(:lower_wrap_around?, true)

        expect(bit_fields[1]).to have_property(:upper_wrap_around?, true)
        expect(bit_fields[1]).to have_property(:lower_wrap_around?, true)

        expect(bit_fields[2]).to have_property(:upper_wrap_around?, true)
        expect(bit_fields[2]).to have_property(:lower_wrap_around?, true)

        expect(bit_fields[3]).to have_property(:upper_wrap_around?, true)
        expect(bit_fields[3]).to have_property(:lower_wrap_around?, true)
      end
    end

    context 'falseが設定された場合' do
      specify '上端下端ともに飽和設定' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type [:counter, wrap_around: false   ]; initial_value 0 }
            bit_field { name :field_1; bit_assignment width: 2; type [:counter, wrap_around: 'false' ]; initial_value 0 }
            bit_field { name :field_2; bit_assignment width: 2; type [:counter, wrap_around: 'no'    ]; initial_value 0 }
            bit_field { name :field_3; bit_assignment width: 2; type [:counter, wrap_around: 'off'   ]; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:upper_wrap_around?, false)
        expect(bit_fields[0]).to have_property(:lower_wrap_around?, false)

        expect(bit_fields[1]).to have_property(:upper_wrap_around?, false)
        expect(bit_fields[1]).to have_property(:lower_wrap_around?, false)

        expect(bit_fields[2]).to have_property(:upper_wrap_around?, false)
        expect(bit_fields[2]).to have_property(:lower_wrap_around?, false)

        expect(bit_fields[3]).to have_property(:upper_wrap_around?, false)
        expect(bit_fields[3]).to have_property(:lower_wrap_around?, false)
      end
    end

    context 'upper_onlyが指定された場合' do
      specify '上端のみ回り込み設定' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type [:counter, wrap_around: :upper_only  ]; initial_value 0 }
            bit_field { name :field_1; bit_assignment width: 2; type [:counter, wrap_around: 'upper_only' ]; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:upper_wrap_around?, true)
        expect(bit_fields[0]).to have_property(:lower_wrap_around?, false)

        expect(bit_fields[1]).to have_property(:upper_wrap_around?, true)
        expect(bit_fields[1]).to have_property(:lower_wrap_around?, false)
      end
    end

    context 'lower_onlyが指定された場合' do
      specify '下端のみ回り込み設定' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type [:counter, wrap_around: :lower_only  ]; initial_value 0 }
            bit_field { name :field_1; bit_assignment width: 2; type [:counter, wrap_around: 'lower_only' ]; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:upper_wrap_around?, false)
        expect(bit_fields[0]).to have_property(:lower_wrap_around?, true)

        expect(bit_fields[1]).to have_property(:upper_wrap_around?, false)
        expect(bit_fields[1]).to have_property(:lower_wrap_around?, true)
      end
    end

    context 'true/false/upper_only/lower_only以外が指定された場合' do
      it 'SourceErrorを起こす' do
        [:foo, 'foo', nil, 1, Object.new, [], {}].each do |value|
          expect {
            create_bit_fields do
              register do
                name :foo
                bit_field { name :field_0; bit_assignment width: 2; type [:counter, wrap_around: value]; initial_value 0 }
              end
            end
          }.to raise_source_error "invalid value for wrap_around option: #{value.inspect}"
        end
      end
    end
  end

  describe '上限値下限値設定' do
    specify 'upper_limit/lower_limitで上限値下限値を設定できる' do
      bit_fields = create_bit_fields do
        register do
          name :foo
          bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 6    , lower_limit: 1  ]; initial_value 3 }
          bit_field { name :field_1; bit_assignment width: 3; type [:counter, upper_limit: '0x6', lower_limit: '1']; initial_value 3 }
        end
      end

      expect(bit_fields[0]).to have_property(:upper_limit, 6)
      expect(bit_fields[0]).to have_property(:lower_limit, 1)

      expect(bit_fields[1]).to have_property(:upper_limit, 6)
      expect(bit_fields[1]).to have_property(:lower_limit, 1)
    end

    context '未指定の場合' do
      specify '最大値、最小値が上限値、下限値になる' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 6 ]; initial_value 3 }
            bit_field { name :field_1; bit_assignment width: 3; type [:counter, lower_limit: 1 ]; initial_value 3 }
            bit_field { name :field_2; bit_assignment width: 3; type [:counter, ]; initial_value 3 }
          end
        end

        expect(bit_fields[0]).to have_property(:upper_limit, 6)
        expect(bit_fields[0]).to have_property(:lower_limit, 0)

        expect(bit_fields[1]).to have_property(:upper_limit, 7)
        expect(bit_fields[1]).to have_property(:lower_limit, 1)

        expect(bit_fields[2]).to have_property(:upper_limit, 7)
        expect(bit_fields[2]).to have_property(:lower_limit, 0)
      end
    end

    context '上端下端の両方が飽和設定ではない場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, wrap_around: :upper_only, upper_limit: 7]; initial_value 3 }
            end
          end
        }.to raise_source_error 'upper_limit is allowed only when both ends saturate: wrap_around upper_only'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, wrap_around: :upper_only, lower_limit: 0]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit is allowed only when both ends saturate: wrap_around upper_only'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, wrap_around: :lower_only, upper_limit: 7]; initial_value 3 }
            end
          end
        }.to raise_source_error 'upper_limit is allowed only when both ends saturate: wrap_around lower_only'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, wrap_around: :lower_only, lower_limit: 0]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit is allowed only when both ends saturate: wrap_around lower_only'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, wrap_around: true, upper_limit: 7]; initial_value 3 }
            end
          end
        }.to raise_source_error 'upper_limit is allowed only when both ends saturate: wrap_around true'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, wrap_around: true, lower_limit: 0]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit is allowed only when both ends saturate: wrap_around true'
      end
    end

    context '下限値が上限値と一致する場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 4, lower_limit: 4]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit must be less than upper_limit: lower_limit 4 upper_limit 4'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 0]; initial_value 0 }
            end
          end
        }.to raise_source_error 'lower_limit must be less than upper_limit: lower_limit 0 upper_limit 0'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, lower_limit: 7]; initial_value 0 }
            end
          end
        }.to raise_source_error 'lower_limit must be less than upper_limit: lower_limit 7 upper_limit 7'
      end
    end

    context '下限値が上限値より大きい場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 0, lower_limit: 1]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit must be less than upper_limit: lower_limit 1 upper_limit 0'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 6, lower_limit: 7]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit must be less than upper_limit: lower_limit 7 upper_limit 6'
      end
    end

    context '上限値、下限値がビット幅に収まらない場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 8]; initial_value 3 }
            end
          end
        }.to raise_source_error 'upper_limit is out of range: upper_limit 8 range 0..7'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: -1]; initial_value 3 }
            end
          end
        }.to raise_source_error 'upper_limit is out of range: upper_limit -1 range 0..7'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, lower_limit: -1]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit is out of range: lower_limit -1 range 0..7'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, lower_limit: 8]; initial_value 3 }
            end
          end
        }.to raise_source_error 'lower_limit is out of range: lower_limit 8 range 0..7'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 7, lower_limit: 0]; initial_value 3 }
            end
          end
        }.not_to raise_error
      end
    end

    context '初期値が上限値、下限値の範囲外の場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 4]; initial_value 5 }
            end
          end
        }.to raise_source_error 'initial_value is out of count range: initial_value 5 range 0..4'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 4]; initial_value 4 }
            end
          end
        }.not_to raise_error

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: 4]; initial_value default: 5 }
            end
          end
        }.to raise_source_error 'initial_value is out of count range: initial_value 5 range 0..4'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3, sequence_size: 2; type [:counter, upper_limit: 4]; initial_value [4, 5] }
            end
          end
        }.to raise_source_error 'initial_value is out of count range: initial_value 5 range 0..4'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, lower_limit: 4]; initial_value 3 }
            end
          end
        }.to raise_source_error 'initial_value is out of count range: initial_value 3 range 4..7'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, lower_limit: 4]; initial_value 4 }
            end
          end
        }.not_to raise_error

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, lower_limit: 4]; initial_value default: 3 }
            end
          end
        }.to raise_source_error 'initial_value is out of count range: initial_value 3 range 4..7'

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3, sequence_size: 2; type [:counter, lower_limit: 4]; initial_value [4, 3] }
            end
          end
        }.to raise_source_error 'initial_value is out of count range: initial_value 3 range 4..7'
      end
    end

    context '上限値、下限値が整数に変換できない場合' do
      it 'SourceErrorを起こす' do
        [true, false, 'foo', '0xef_gh', Object.new, [], {}].each do |value|
          expect {
            create_bit_fields do
              register do
                name :foo
                bit_field { name :field_0; bit_assignment width: 3; type [:counter, upper_limit: value]; initial_value 3 }
              end
            end
          }.to raise_source_error "cannot convert #{value.inspect} into upper_limit"

          expect {
            create_bit_fields do
              register do
                name :foo
                bit_field { name :field_0; bit_assignment width: 3; type [:counter, lower_limit: value]; initial_value 3 }
              end
            end
          }.to raise_source_error "cannot convert #{value.inspect} into lower_limit"
        end
      end
    end
  end

  describe '初期化入力設定' do
    context '未指定の場合' do
      specify '初期化入力は無効' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type :counter; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:use_clear, false)
        expect(bit_fields[0]).to have_property(:external_clear, false)
      end
    end

    context '初期化入力が内部参照の場合' do
      specify 'referenceとして指定する' do
        bit_fields = create_bit_fields do
          register do
            name :foo_0
            bit_field { name :field_0; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
          end
          register do
            name :foo_1
            bit_field { name :field_0; bit_assignment width: 2; type :counter; initial_value 0; reference 'foo_0.field_0' }
          end
        end

        expect(bit_fields[1]).to have_property(:use_clear, true)
        expect(bit_fields[1]).to have_property(:external_clear, false)
      end

      specify '1ビット幅以上の参照ビットフィールドの指定が必要' do
        expect {
          create_bit_fields do
            register do
              name :foo_0
              bit_field { name :foo_0; bit_assignment lsb: 0, width: 2; type :counter; initial_value 0; reference 'foo_1.foo_1' }
            end
            register do
              name :foo_1
              bit_field { name :foo_1; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end

            register do
              name :bar_0
              bit_field { name :bar_0; bit_assignment lsb: 0, width: 1; type :counter; initial_value 0; reference 'bar_1.bar_1' }
            end
            register do
              name :bar_1
              bit_field { name :bar_1; bit_assignment lsb: 0, width: 2; type :rw; initial_value 0 }
            end
          end
        }.not_to raise_error
      end
    end

    context '初期化入力が外部入力の場合' do
      specify 'use_clearオプションにtrueを指定する' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type [:counter, use_clear: true  ]; initial_value 0 }
            bit_field { name :field_1; bit_assignment width: 2; type [:counter, use_clear: 'true']; initial_value 0 }
            bit_field { name :field_2; bit_assignment width: 2; type [:counter, use_clear: 'yes' ]; initial_value 0 }
            bit_field { name :field_3; bit_assignment width: 2; type [:counter, use_clear: 'on'  ]; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:use_clear, true)
        expect(bit_fields[0]).to have_property(:external_clear, true)

        expect(bit_fields[1]).to have_property(:use_clear, true)
        expect(bit_fields[1]).to have_property(:external_clear, true)

        expect(bit_fields[2]).to have_property(:use_clear, true)
        expect(bit_fields[2]).to have_property(:external_clear, true)

        expect(bit_fields[3]).to have_property(:use_clear, true)
        expect(bit_fields[3]).to have_property(:external_clear, true)
      end
    end

    context '初期化入力を無効にする場合' do
      specify 'use_clearオプションにfalseを指定する' do
        bit_fields = create_bit_fields do
          register do
            name :foo
            bit_field { name :field_0; bit_assignment width: 2; type [:counter, use_clear: false  ]; initial_value 0 }
            bit_field { name :field_1; bit_assignment width: 2; type [:counter, use_clear: 'false']; initial_value 0 }
            bit_field { name :field_2; bit_assignment width: 2; type [:counter, use_clear: 'no'   ]; initial_value 0 }
            bit_field { name :field_3; bit_assignment width: 2; type [:counter, use_clear: 'off'  ]; initial_value 0 }
          end
        end

        expect(bit_fields[0]).to have_property(:use_clear, false)
        expect(bit_fields[0]).to have_property(:external_clear, false)

        expect(bit_fields[1]).to have_property(:use_clear, false)
        expect(bit_fields[1]).to have_property(:external_clear, false)

        expect(bit_fields[2]).to have_property(:use_clear, false)
        expect(bit_fields[2]).to have_property(:external_clear, false)

        expect(bit_fields[3]).to have_property(:use_clear, false)
        expect(bit_fields[3]).to have_property(:external_clear, false)
      end
    end

    context 'referenceとuse_clearが同時に指定された場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_bit_fields do
            register do
              name :foo_0
              bit_field { name :field_0; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
            register do
              name :foo_1
              bit_field { name :field_0; bit_assignment width: 2; type [:counter, use_clear: true]; initial_value 0; reference 'foo_0.field_0' }
            end
          end
        }.to raise_source_error 'use_clear and reference are mutually exclusive'

        expect {
          create_bit_fields do
            register do
              name :foo_0
              bit_field { name :field_0; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
            register do
              name :foo_1
              bit_field { name :field_0; bit_assignment width: 2; type [:counter, use_clear: false]; initial_value 0; reference 'foo_0.field_0' }
            end
          end
        }.to raise_source_error 'use_clear and reference are mutually exclusive'
      end
    end

    context 'use_clearにtrue/false以外が指定された場合' do
      it 'SourceErrorを起こす' do
        [:foo, 'foo', :upper_only, :lower_only, nil, 1, Object.new, [], {}].each do |value|
          expect {
            create_bit_fields do
              register do
                name :foo
                bit_field { name :field_0; bit_assignment width: 2; type [:counter, use_clear: value]; initial_value 0 }
              end
            end
          }.to raise_source_error "invalid value for use_clear option: #{value.inspect}"
        end
      end
    end
  end

  context '不明なオプションが指定された場合' do
    it 'SourceErrorを起こす' do
      [nil, true, false, :foo, 'foo', 1, Object.new].each do |opt|
        message =
          if opt.is_a?(String)
            "unknown option is given: #{opt.to_sym.inspect}"
          else
            "unknown option is given: #{opt.inspect}"
          end

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, opt => true]; initial_value 0 }
            end
          end
        }.to raise_source_error message

        expect {
          create_bit_fields do
            register do
              name :foo
              bit_field { name :field_0; bit_assignment width: 3; type [:counter, wrap_around: true, opt => 6]; initial_value 0 }
            end
          end
        }.to raise_source_error message
      end
    end
  end
end
