# frozen_string_literal: true

RSpec.describe 'register/interrupt' do
  include_context 'clean-up builder'
  include_context 'register map common'

  before(:all) do
    RgGen.enable(:global, [:address_width, :enable_wide_register])
    RgGen.enable(:register_block, [:byte_size, :bus_width])
    RgGen.enable(:register_file, [:name, :offset_address, :size])
    RgGen.enable(:register, [:name, :offset_address, :size, :type, :interrupt])
    RgGen.enable(:register, :type, [:external])
    RgGen.enable(:bit_field, [:name, :bit_assignment, :initial_value, :reference, :type])
    RgGen.enable(:bit_field, :type, [:ro, :rw, :wo])
  end

  def create_registers(&block)
    register_map = create_register_map do
      register_block do
        byte_size 256
        instance_eval(&block)
      end
    end
    register_map.registers
  end

  matcher :match_interrupt do |name, sources, source_bits|
    match do |actual|
      expected_sources = sources.map { |s| equal(s) }
      values_match?(name, actual.name) && values_match?(expected_sources, actual.sources) && values_match?(source_bits, actual.source_bits)
    end
  end

  describe '割り込みの設定' do
    specify '割り込み名と割り込み源を指定できる' do
      registers = create_registers do
        register do
          name 'register_0'
          interrupt irq: [:field_0]
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_1'
          interrupt 'halt' => ['field_0', 'field_1']
          bit_field { name :field_0; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
          bit_field { name :field_1; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
        end
      end

      bit_fields = registers[0].bit_fields
      expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x1)]))

      bit_fields = registers[1].bit_fields
      expect(registers[1]).to have_property(:interrupts, match([match_interrupt(:halt, [bit_fields[0], bit_fields[1]], 0x3)]))

      registers = create_registers do
        register do
          name 'register_0'
          interrupt 'irq: field_0'
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_1'
          interrupt 'halt: field_0, field_1'
          bit_field { name :field_0; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
          bit_field { name :field_1; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
        end
      end

      bit_fields = registers[0].bit_fields
      expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x1)]))

      bit_fields = registers[1].bit_fields
      expect(registers[1]).to have_property(:interrupts, match([match_interrupt(:halt, [bit_fields[0], bit_fields[1]], 0x3)]))
    end

    describe '割り込み源の性質' do
      specify 'アクセス属性がRWのビットフィールドを割り込み源に指定できる' do
        registers = create_registers do
          register do
            name 'register_0'
            interrupt irq: ['field_0']
            bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
          end
        end

        bit_fields = registers[0].bit_fields
        expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x1)]))
      end

      specify 'アクセス属性がROのビットフィールドを割り込み源に指定できる' do
        registers = create_registers do
          register do
            name 'register_0'
            interrupt irq: ['field_0']
            bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :ro; initial_value 0 }
          end
        end

        bit_fields = registers[0].bit_fields
        expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x1)]))
      end

      specify 'アクセス属性がWOのビットフィールドを割り込み源に指定できる' do
        registers = create_registers do
          register do
            name 'register_0'
            interrupt irq: ['field_0']
            bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :wo; initial_value 0 }
          end
        end

        bit_fields = registers[0].bit_fields
        expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x1)]))
      end

      specify '複数ビット幅のビットフィールドを割り込み源に指定できる' do
        registers = create_registers do
          register do
            name 'register_0'
            interrupt irq: ['field_0']
            bit_field { name 'field_0'; bit_assignment lsb: 0, width: 2; type :rw; initial_value 0 }
          end

          register do
            name 'register_1'
            interrupt irq: ['field_0']
            bit_field { name 'field_0'; bit_assignment lsb: 0, width: 32; type :rw; initial_value 0 }
          end
        end

        bit_fields = registers[0].bit_fields
        expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x3)]))

        bit_fields = registers[1].bit_fields
        expect(registers[1]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0xFFFF_FFFF)]))
      end

      specify '配列状ビットフィールドを割り込み源に指定できる' do
        registers = create_registers do
          register do
            name 'register_0'
            interrupt irq: ['field_0']
            bit_field { name 'field_0'; bit_assignment lsb: 0, width: 8, sequence_size: 4; type :rw; initial_value 0 }
          end

          register do
            name 'register_1'
            interrupt irq: ['field_0']
            bit_field { name 'field_0'; bit_assignment lsb: 0, width: 4, sequence_size: 4, step: 8; type :rw; initial_value 0 }
          end
        end

        bit_fields = registers[0].bit_fields
        expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0xFFFF_FFFF)]))

        bit_fields = registers[1].bit_fields
        expect(registers[1]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x0F0F_0F0F)]))
      end
    end

    specify '配列状レジスタに割り込みを指定できる' do
      registers = create_registers do
        register do
          name 'register_0'
          interrupt irq: ['field_0']
          size [2]
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 8; type :rw; initial_value 0 }
        end

        register do
          name 'register_1'
          interrupt irq: ['field_0']
          size [2, 3]
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 8; type :rw; initial_value 0 }
        end
      end

      bit_fields = registers[0].bit_fields
      expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0xFF)]))

      bit_fields = registers[1].bit_fields
      expect(registers[1]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0xFF)]))
    end

    specify '幅がバス幅を超えるレジスタに割り込みを指定できる' do
      registers = create_registers do
        register do
          name 'register_0'
          interrupt irq: ['field_0']
          bit_field { name 'field_0'; bit_assignment lsb: 32, width: 8; type :rw; initial_value 0 }
        end

        register do
          name 'register_1'
          interrupt irq: ['field_0']
          bit_field { name 'field_0'; bit_assignment lsb: 31, width: 2; type :rw; initial_value 0 }
        end
      end

      bit_fields = registers[0].bit_fields
      expect(registers[0]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x0000_00FF_0000_0000)]))

      bit_fields = registers[1].bit_fields
      expect(registers[1]).to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x0000_0001_8000_0000)]))
    end

    specify '複数割り込みを設定できる' do
      registers = create_registers do
        register do
          name 'register_0'
          interrupt irq: ['field_0'], halt: ['field_1', 'field_2']
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
          bit_field { name 'field_1'; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
          bit_field { name 'field_2'; bit_assignment lsb: 2, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_1'
          interrupt <<~'IRQ'
            irq: field_0
            halt: field_1, field_2
          IRQ
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
          bit_field { name 'field_1'; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
          bit_field { name 'field_2'; bit_assignment lsb: 2, width: 1; type :rw; initial_value 0 }
        end
      end

      bit_fields = registers[0].bit_fields
      expect(registers[0])
        .to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x1), match_interrupt(:halt, [bit_fields[1], bit_fields[2]], 0x6)]))

      bit_fields = registers[1].bit_fields
      expect(registers[1])
        .to have_property(:interrupts, match([match_interrupt(:irq, [bit_fields[0]], 0x1), match_interrupt(:halt, [bit_fields[1], bit_fields[2]], 0x6)]))
    end

    specify '必須の設定ではない' do
      registers = create_registers do
        register do
          name 'register_0'
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_1'
          interrupt(nil)
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_2'
          interrupt({})
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_3'
          interrupt([])
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_4'
          interrupt('')
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end
      end

      expect(registers[0]).to have_property(:interrupts, be_nil)
      expect(registers[1]).to have_property(:interrupts, be_nil)
      expect(registers[2]).to have_property(:interrupts, be_nil)
      expect(registers[3]).to have_property(:interrupts, be_nil)
      expect(registers[4]).to have_property(:interrupts, be_nil)
    end
  end

  describe '表示可能オブジェクト' do
    it '割り込み一覧を返す' do
      registers = create_registers do
        register do
          name 'register_0'
          interrupt irq: [:field_0]
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_1'
          interrupt irq: ['field_0', 'field_1'], halt: ['field_2']
          bit_field { name :field_0; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
          bit_field { name :field_1; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
          bit_field { name :field_2; bit_assignment lsb: 2, width: 1; type :rw; initial_value 0 }
        end

        register do
          name 'register_2'
          bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
        end
      end

      expect(registers[0].printables[:interrupt]).to match(['irq: field_0'])
      expect(registers[1].printables[:interrupt]).to match(['irq: field_0 field_1', 'halt: field_2'])
      expect(registers[2].printables[:interrupt]).to be_nil
    end
  end

  describe 'エラーチェック' do
    context '割り込み設定が要素を持つHashではない場合' do
      it 'SourceErrorを起こす' do
        [true, false, 0, 'foo', :foo, [:foo], Object.new].each do |value|
          expect {
            create_registers do
              register do
                name 'register_0'
                interrupt value
                bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              end
            end
          }.to raise_source_error "illegal input value for interrupt specification: #{value.inspect}"
        end
      end
    end

    context '割り込み名が文字列ではない場合' do
      it 'SourceErrorを起こす' do
        [nil, true, false, 0, [], {}, Object.new].each do |value|
          expect {
            create_registers do
              register do
                name 'register_0'
                interrupt value => ['field_0']
                bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              end
            end
          }.to raise_source_error "illegal input value for interrupt name: #{value.inspect}"
        end
      end
    end

    context '割り込み源が文字列ではない場合' do
      it 'SourceErrorを起こす' do
        [nil, true, false, 0, [], {}, Object.new].each do |value|
          expect {
            create_registers do
              register do
                name 'register_0'
                interrupt irq: [value]
                bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              end
            end
          }.to raise_source_error "illegal input value for interrupt source: #{value.inspect}"
        end
      end
    end

    context '割り込み名が識別子になっていない場合' do
      it 'SourceErrorを起こす' do
        [
          random_string(/[0-9][a-z_]/i),
          random_string(/[a-z_]{2}[[:punct:]&&[^_]][0-9a-z_]{2}/i),
          random_string(/[a-z_]{2}\s+[a-z_]{2}/i)
        ].each do |value|
          expect {
            create_registers do
              register do
                name 'register_0'
                interrupt value => ['field_0']
                bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              end
            end
          }.to raise_source_error "illegal input value for interrupt name: #{value.inspect}"
        end
      end
    end

    context '割り込み名がビットフィールド名と重複している場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt 'field_0' => ['field_0']
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'duplicated interrupt name: field_0'

        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt 'field_1' => ['field_0']
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              bit_field { name 'field_1'; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'duplicated interrupt name: field_1'
      end
    end

    context '割り込み名が他の割り込み名と重複している場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt irq: ['field_0'], 'irq' => ['field_1']
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              bit_field { name 'field_1'; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'duplicated interrupt name: irq'

        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt <<~'IRQ'
                irq: field_0
                irq: field_1
              IRQ
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              bit_field { name 'field_1'; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'duplicated interrupt name: irq'
      end
    end

    context '割り込み源設定が要素を持つ配列ではない場合' do
      it 'SourceErrorを起こす' do
        [nil, true, false, 0, 'field_0', :'field_0', [], {}, Object.new].each do |value|
          expect {
            create_registers do
              register do
                name 'register_0'
                interrupt irq: value
                bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              end
            end
          }.to raise_source_error "illegal input value for interrupt sources: #{value.inspect}"
        end
      end
    end

    context '指定した割り込み源が重複している場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt irq: ['field_0', :field_0]
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'duplicated interrupt source: field_0'

        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt irq: ['field_0', 'field_1', 'field_0']
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
              bit_field { name 'field_1'; bit_assignment lsb: 1, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'duplicated interrupt source: field_0'
      end
    end

    context '指定した割り込み源が見つからなかった場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt irq: ['field_1']
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'no such bit field for interrupt source found: field_1'

        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt irq: ['field_0', 'field_1']
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'no such bit field for interrupt source found: field_1'

        expect {
          create_registers do
            register do
              name 'register_0'
              interrupt irq: ['field_1']
              bit_field { name 'field_0'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
            register do
              name 'register_1'
              bit_field { name 'field_1'; bit_assignment lsb: 0, width: 1; type :rw; initial_value 0 }
            end
          end
        }.to raise_source_error 'no such bit field for interrupt source found: field_1'
      end
    end

    context 'ビットフィールドを持てないレジスタに割り込みを設定した場合' do
      it 'SourceErrorを起こす' do
        expect {
          create_registers do
            register do
              name 'register_0'
              type :external
              size [4]
              interrupt irq: ['bit_field_0']
            end
          end
        }.to raise_source_error 'interrupt cannot be specified for register without bit fields'
      end
    end
  end
end
