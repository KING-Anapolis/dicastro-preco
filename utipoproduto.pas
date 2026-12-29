unit uTipoProduto;

{ Tipos de produto (TB_PRODUTO.PRD_TIPO_PRODUTO) e o filtro escolhido nas
  configurações. Sem nada gravado no Conf.INI, todos os tipos aparecem.

  N, U e A: up-migrations\referencia\dominios.yaml. S, B e G: up_loader.js do
  mesmo projeto. M, P, R, E e K: deduzidos de uma base real, cruzando com o
  tipo de item SPED (PRDT_TIPO_PRODUTO) e as descrições dos produtos. }

{$mode ObjFPC}{$H+}
{$codepage utf8}

interface

uses
  Classes, SysUtils;

type
  TTipoProduto = record
    Codigo: String;
    Nome: String;
  end;

const
  { código fora da lista ou em branco, para nenhum produto sumir sem aviso }
  TIPO_OUTROS = '*';

  TIPOS_PRODUTO: array[0..11] of TTipoProduto = (
    (Codigo: 'N'; Nome: 'Revenda'),
    (Codigo: 'K'; Nome: 'Kit'),
    (Codigo: 'P'; Nome: 'Produto acabado'),
    (Codigo: 'R'; Nome: 'Em processo'),
    (Codigo: 'M'; Nome: 'Matéria-prima'),
    (Codigo: 'E'; Nome: 'Embalagem'),
    (Codigo: 'U'; Nome: 'Uso e consumo'),
    (Codigo: 'A'; Nome: 'Ativo imobilizado'),
    (Codigo: 'S'; Nome: 'Serviço'),
    (Codigo: 'B'; Nome: 'Balança'),
    (Codigo: 'G'; Nome: 'Grade / variações'),
    (Codigo: TIPO_OUTROS; Nome: 'Outros'));

{ Códigos separados por vírgula; vazio significa todos. }
function TiposEscolhidos: String;
procedure GravarTiposEscolhidos(const ATipos: String);
function TipoMarcado(const ATipos, ACodigo: String): Boolean;
{ Nomes dos tipos escolhidos; vazio quando são todos. }
function NomesDosTipos(const ATipos: String): String;
{ Condição SQL para o campo informado; '1 = 1' quando são todos. }
function CondicaoTipo(const ACampo, ATipos: String): String;
{ Troca a linha marcada com MARCA_TIPO na consulta pela condição atual. }
procedure AplicarFiltroTipo(ASQL: TStrings; const APrefixo: String);

const
  MARCA_TIPO = '/*TIPO*/';

implementation

uses
  uFuncoes;

function TipoMarcado(const ATipos, ACodigo: String): Boolean;
begin
  Result := (ATipos = '') or (Pos(',' + ACodigo + ',', ',' + ATipos + ',') > 0);
end;

{ Só deixa passar códigos conhecidos: o texto do INI vai para o SQL. }
function Normalizar(const ATipos: String): String;
var
  T: TTipoProduto;
  Limpo: String;
  Quantos: Integer;
begin
  Result := '';
  Quantos := 0;
  Limpo := UpperCase(StringReplace(ATipos, ' ', '', [rfReplaceAll]));
  if Limpo = '' then Exit;
  for T in TIPOS_PRODUTO do
    if TipoMarcado(Limpo, T.Codigo) then
    begin
      if Result <> '' then Result := Result + ',';
      Result := Result + T.Codigo;
      Inc(Quantos);
    end;
  if Quantos = Length(TIPOS_PRODUTO) then Result := '';
end;

function TiposEscolhidos: String;
begin
  Result := Normalizar(PLerINI('DICASTRO', 'TIPOS_PRODUTO', ''));
end;

procedure GravarTiposEscolhidos(const ATipos: String);
begin
  PGravaINI('DICASTRO', 'TIPOS_PRODUTO', Normalizar(ATipos));
end;

function NomesDosTipos(const ATipos: String): String;
var
  T: TTipoProduto;
begin
  Result := '';
  if ATipos = '' then Exit;
  for T in TIPOS_PRODUTO do
    if TipoMarcado(ATipos, T.Codigo) then
    begin
      if Result <> '' then Result := Result + ', ';
      Result := Result + T.Nome;
    end;
end;

function CondicaoTipo(const ACampo, ATipos: String): String;
var
  T: TTipoProduto;
  Marcados, Conhecidos: String;

  procedure Juntar(var ALista: String; const ACodigo: String);
  begin
    if ALista <> '' then ALista := ALista + ',';
    ALista := ALista + '''' + ACodigo + '''';
  end;

begin
  if ATipos = '' then Exit('1 = 1');
  Marcados := '';
  Conhecidos := '';
  for T in TIPOS_PRODUTO do
    if T.Codigo <> TIPO_OUTROS then
    begin
      Juntar(Conhecidos, T.Codigo);
      if TipoMarcado(ATipos, T.Codigo) then Juntar(Marcados, T.Codigo);
    end;
  Result := '';
  if Marcados <> '' then
    Result := ACampo + ' IN (' + Marcados + ')';
  if TipoMarcado(ATipos, TIPO_OUTROS) then
  begin
    if Result <> '' then Result := Result + ' OR ';
    Result := Result + ACampo + ' IS NULL OR ' + ACampo + ' NOT IN (' +
      Conhecidos + ')';
  end;
  Result := '(' + Result + ')';
end;

procedure AplicarFiltroTipo(ASQL: TStrings; const APrefixo: String);
var
  I: Integer;
  Linha: String;
begin
  Linha := APrefixo + CondicaoTipo('P.PRD_TIPO_PRODUTO', TiposEscolhidos) +
    ' ' + MARCA_TIPO;
  for I := 0 to ASQL.Count - 1 do
    if Pos(MARCA_TIPO, ASQL[I]) > 0 then
    begin
      { trocar o SQL fecha a consulta: só quando mudou }
      if ASQL[I] <> Linha then ASQL[I] := Linha;
      Exit;
    end;
  raise Exception.Create('Consulta sem a marca do filtro de tipo de produto.');
end;

end.
