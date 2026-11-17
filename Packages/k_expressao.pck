create or replace package k_expressao is

  type t_params is table of varchar2(256);

  function f_buscar_expr(prm_cd_expr  expressao.cd_expressao%type,
                         prm_vt_param t_params default null)
    return varchar2;
    
  procedure p_mostra_msg(prm_ds_texto varchar2,
                         prm_dm_tipo  varchar2 default 'IN');
    
  procedure p_mostra_msg(prm_cd_expr  expressao.cd_expressao%type,
                         prm_vt_param t_params default null);

end k_expressao;
/
create or replace package body k_expressao is
  
  type typ_expressao is record (ds_texto expressao.ds_expressao%type,
                                dm_tipo  expressao.dm_tipo%type);
                                
  type typ_vt_expr is table of typ_expressao index by varchar2(45);
  
  aux_vt_expr typ_vt_expr;

  procedure p_carrega_expr(prm_cd_expr expressao.cd_expressao%type)
    is
      aux_expr typ_expressao;
    begin
      select e.ds_expressao,
             e.dm_tipo
        into aux_expr.ds_texto,
             aux_expr.dm_tipo
        from expressao e
       where e.cd_expressao = prm_cd_expr;
      
      aux_vt_expr(to_char(prm_cd_expr)) := aux_expr;
      
    end;
  
  function f_texto(prm_cd_expr expressao.cd_expressao%type)
    return expressao.ds_expressao%type
    is
    begin
      if not aux_vt_expr.exists(to_char(prm_cd_expr)) then
        p_carrega_expr(prm_cd_expr);
      end if;
      return aux_vt_expr(to_char(prm_cd_expr)).ds_texto;
    end;
  
  function f_tipo(prm_cd_expr expressao.cd_expressao%type)
    return expressao.dm_tipo%type
    is
    begin
      if not aux_vt_expr.exists(to_char(prm_cd_expr)) then
        p_carrega_expr(prm_cd_expr);
      end if;
      return aux_vt_expr(to_char(prm_cd_expr)).dm_tipo;
    end;
    
  function f_buscar_expr(prm_cd_expr  expressao.cd_expressao%type,
                         prm_vt_param t_params default null)
    return varchar2
    is
      aux_ds_expressao varchar2(4000) := f_texto(prm_cd_expr);
    begin
      if prm_vt_param is not null then
        for prm in 1 .. prm_vt_param.count loop
          aux_ds_expressao := replace(aux_ds_expressao, ':'||prm, prm_vt_param(prm));
        end loop;
      end if;
      
      return aux_ds_expressao;
    end;
  
  procedure p_mostra_msg(prm_ds_texto varchar2,
                         prm_dm_tipo  varchar2 default 'IN')
    is
    begin
      case prm_dm_tipo
        when 'SU' then
          apex_util.set_session_state('P0_MESSAGE', prm_ds_texto);
          apex_util.set_session_state('P0_MESSAGE_TYPE', 'SUCCESS');
        
        when 'IN' then
          apex_util.set_session_state('P0_MESSAGE', prm_ds_texto);
          apex_util.set_session_state('P0_MESSAGE_TYPE', 'INFO');
        
        when 'WA' then
          apex_util.set_session_state('P0_MESSAGE', prm_ds_texto);
          apex_util.set_session_state('P0_MESSAGE_TYPE', 'WARNING');
        
        when 'ER' then
          p_mostra_erro(prm_ds_texto);
        
        else
          apex_util.set_session_state('P0_MESSAGE', prm_ds_texto);
          apex_util.set_session_state('P0_MESSAGE_TYPE', 'PLAIN');
      end case;
          
    end;
    
  procedure p_mostra_msg(prm_cd_expr  expressao.cd_expressao%type,
                         prm_vt_param t_params default null)
    is
    begin
      p_mostra_msg(f_buscar_expr(prm_cd_expr, prm_vt_param), 
                   f_tipo(prm_cd_expr));
    end;
  
end k_expressao;
/
