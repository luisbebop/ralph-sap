# frozen_string_literal: true

require "test_helper"
require "nokogiri"

class Fiscal::Nfe::XmlBuilderTest < ActiveSupport::TestCase
  setup do
    @company = companies(:default)
    @document = fiscal_documents(:nfe_draft)
    Current.company = @company
  end

  test "generates valid XML for NFe" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call

    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"
    assert_not_nil result.xml
    assert result.errors.empty?
  end

  test "returns XML as string" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call

    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"
    assert_kind_of String, result.xml
    assert result.xml.start_with?("<?xml")
  end

  test "XML contains NFe namespace" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    nfe_node = xml_doc.at_xpath("//xmlns:NFe", "xmlns" => "http://www.portalfiscal.inf.br/nfe")
    assert_not_nil nfe_node
  end

  test "XML contains infNFe with correct version" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    inf_nfe = xml_doc.at_xpath("//xmlns:infNFe", "xmlns" => "http://www.portalfiscal.inf.br/nfe")
    assert_not_nil inf_nfe
    assert_equal "4.00", inf_nfe["versao"]
  end

  test "XML contains ide section with required fields" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    # Check required ide fields
    assert_not_nil xml_doc.at_xpath("//xmlns:ide/xmlns:cUF", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ide/xmlns:natOp", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ide/xmlns:mod", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ide/xmlns:serie", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ide/xmlns:dhEmi", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ide/xmlns:tpNF", ns)
  end

  test "XML ide section has correct mod value for NFe" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    mod = xml_doc.at_xpath("//xmlns:ide/xmlns:mod", ns).text
    assert_equal "55", mod # NFe model
  end

  test "XML ide section has correct tpNF for outgoing" do
    @document.operation_type = :outgoing
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    tp_nf = xml_doc.at_xpath("//xmlns:ide/xmlns:tpNF", ns).text
    assert_equal "1", tp_nf # 1 = Saida
  end

  test "XML ide section has correct tpNF for incoming" do
    @document = fiscal_documents(:nfe_entrada)
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    tp_nf = xml_doc.at_xpath("//xmlns:ide/xmlns:tpNF", ns).text
    assert_equal "0", tp_nf # 0 = Entrada
  end

  test "XML contains emit section with company data" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    # Check emit section
    assert_not_nil xml_doc.at_xpath("//xmlns:emit/xmlns:CNPJ", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:emit/xmlns:xNome", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:emit/xmlns:enderEmit", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:emit/xmlns:CRT", ns)

    cnpj = xml_doc.at_xpath("//xmlns:emit/xmlns:CNPJ", ns).text
    assert_equal @company.cnpj.gsub(/\D/, ""), cnpj
  end

  test "XML contains dest section with entity data" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    # Check dest section
    dest = xml_doc.at_xpath("//xmlns:dest", ns)
    assert_not_nil dest
    assert_not_nil xml_doc.at_xpath("//xmlns:dest/xmlns:xNome", ns)
  end

  test "XML contains det sections for each item" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    det_nodes = xml_doc.xpath("//xmlns:det", ns)
    assert_equal @document.items.count, det_nodes.count

    # Check each det has nItem attribute
    det_nodes.each do |det|
      assert_not_nil det["nItem"]
    end
  end

  test "XML det contains prod section with product data" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    prod = xml_doc.at_xpath("//xmlns:det/xmlns:prod", ns)
    assert_not_nil prod

    # Required prod fields
    assert_not_nil xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:cProd", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:xProd", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:CFOP", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:uCom", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:qCom", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:vUnCom", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:vProd", ns)
  end

  test "XML det contains imposto section with tax data" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    imposto = xml_doc.at_xpath("//xmlns:det/xmlns:imposto", ns)
    assert_not_nil imposto

    # Check ICMS
    icms = xml_doc.at_xpath("//xmlns:det/xmlns:imposto/xmlns:ICMS", ns)
    assert_not_nil icms

    # Check PIS
    pis = xml_doc.at_xpath("//xmlns:det/xmlns:imposto/xmlns:PIS", ns)
    assert_not_nil pis

    # Check COFINS
    cofins = xml_doc.at_xpath("//xmlns:det/xmlns:imposto/xmlns:COFINS", ns)
    assert_not_nil cofins
  end

  test "XML contains total section with ICMSTot" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    total = xml_doc.at_xpath("//xmlns:total", ns)
    assert_not_nil total

    icms_tot = xml_doc.at_xpath("//xmlns:total/xmlns:ICMSTot", ns)
    assert_not_nil icms_tot

    # Check required ICMSTot fields
    assert_not_nil xml_doc.at_xpath("//xmlns:total/xmlns:ICMSTot/xmlns:vBC", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:total/xmlns:ICMSTot/xmlns:vICMS", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:total/xmlns:ICMSTot/xmlns:vProd", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:total/xmlns:ICMSTot/xmlns:vNF", ns)
  end

  test "XML contains transp section" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    transp = xml_doc.at_xpath("//xmlns:transp", ns)
    assert_not_nil transp

    mod_frete = xml_doc.at_xpath("//xmlns:transp/xmlns:modFrete", ns)
    assert_not_nil mod_frete
  end

  test "XML contains pag section" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    pag = xml_doc.at_xpath("//xmlns:pag", ns)
    assert_not_nil pag

    det_pag = xml_doc.at_xpath("//xmlns:pag/xmlns:detPag", ns)
    assert_not_nil det_pag

    assert_not_nil xml_doc.at_xpath("//xmlns:pag/xmlns:detPag/xmlns:tPag", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:pag/xmlns:detPag/xmlns:vPag", ns)
  end

  test "stores generated XML in document" do
    assert_nil @document.xml_content

    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    @document.reload

    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"
    assert_not_nil @document.xml_content
    assert @document.xml_content.include?("<NFe")
  end

  test "fails with error when document has no items" do
    # Create document without items
    document = FiscalDocument.create!(
      company: @company,
      entity: @document.entity,
      user: @document.user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Venda",
      operation_type: :outgoing
    )

    result = Fiscal::Nfe::XmlBuilder.new(document).call

    assert_not result.success?
    assert_includes result.errors, "Documento deve ter pelo menos um item"
  end

  test "fails with error when nature_of_operation is blank" do
    # Create a new document with blank nature_of_operation using SQL
    document = FiscalDocument.create!(
      company: @company,
      entity: @document.entity,
      user: @document.user,
      series: "1",
      issue_date: Time.current,
      nature_of_operation: "Temp",
      operation_type: :outgoing
    )
    # Update directly in DB to bypass validations
    FiscalDocument.where(id: document.id).update_all(nature_of_operation: nil)
    document.reload

    result = Fiscal::Nfe::XmlBuilder.new(document).call

    assert_not result.success?
    assert_includes result.errors, "Natureza da operacao e obrigatoria"
  end

  test "generates infNFe Id with NFe prefix and key" do
    @document.generate_nfe_key
    @document.save!

    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    inf_nfe = xml_doc.at_xpath("//xmlns:infNFe", ns)
    assert_not_nil inf_nfe["Id"]
    assert inf_nfe["Id"].start_with?("NFe")
    assert_equal 47, inf_nfe["Id"].length # "NFe" + 44 digits
  end

  test "generates correct ICMS structure for CST 00" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    # First item has CST 00
    icms00 = xml_doc.at_xpath("//xmlns:det[@nItem='1']/xmlns:imposto/xmlns:ICMS/xmlns:ICMS00", ns)
    assert_not_nil icms00

    assert_not_nil xml_doc.at_xpath("//xmlns:ICMS00/xmlns:orig", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ICMS00/xmlns:CST", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ICMS00/xmlns:modBC", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ICMS00/xmlns:vBC", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ICMS00/xmlns:pICMS", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:ICMS00/xmlns:vICMS", ns)
  end

  test "generates correct PIS structure for CST 01" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    pis_aliq = xml_doc.at_xpath("//xmlns:det[@nItem='1']/xmlns:imposto/xmlns:PIS/xmlns:PISAliq", ns)
    assert_not_nil pis_aliq

    assert_not_nil xml_doc.at_xpath("//xmlns:PISAliq/xmlns:CST", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:PISAliq/xmlns:vBC", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:PISAliq/xmlns:pPIS", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:PISAliq/xmlns:vPIS", ns)
  end

  test "generates correct COFINS structure for CST 01" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    cofins_aliq = xml_doc.at_xpath("//xmlns:det[@nItem='1']/xmlns:imposto/xmlns:COFINS/xmlns:COFINSAliq", ns)
    assert_not_nil cofins_aliq

    assert_not_nil xml_doc.at_xpath("//xmlns:COFINSAliq/xmlns:CST", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:COFINSAliq/xmlns:vBC", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:COFINSAliq/xmlns:pCOFINS", ns)
    assert_not_nil xml_doc.at_xpath("//xmlns:COFINSAliq/xmlns:vCOFINS", ns)
  end

  test "generates verProc with application name" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    ver_proc = xml_doc.at_xpath("//xmlns:ide/xmlns:verProc", ns)
    assert_not_nil ver_proc
    assert_equal "Ralph-SAP 1.0", ver_proc.text
  end

  test "generates tpAmb as 2 for homologation" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    tp_amb = xml_doc.at_xpath("//xmlns:ide/xmlns:tpAmb", ns)
    assert_not_nil tp_amb
    assert_equal "2", tp_amb.text # Homologation environment
  end

  test "formats values with correct decimal precision" do
    result = Fiscal::Nfe::XmlBuilder.new(@document).call
    assert result.success?, "Expected success, got errors: #{result.errors.inspect}"

    xml_doc = Nokogiri::XML(result.xml)
    ns = { "xmlns" => "http://www.portalfiscal.inf.br/nfe" }

    # Values should have 2 decimal places
    v_prod = xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:vProd", ns).text
    assert_match(/^\d+\.\d{2}$/, v_prod)

    # Quantities should have 4 decimal places
    q_com = xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:qCom", ns).text
    assert_match(/^\d+\.\d{4}$/, q_com)

    # Unit values should have 10 decimal places
    v_un_com = xml_doc.at_xpath("//xmlns:det/xmlns:prod/xmlns:vUnCom", ns).text
    assert_match(/^\d+\.\d{10}$/, v_un_com)
  end
end
