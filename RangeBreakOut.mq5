//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
#property copyright ""
#property link      ""
#property version   "1.00"
#property strict
#include <Trade\Trade.mqh>
CTrade trade;
input int OraInizio = 9;
input int OraFine = 10;
input int OraChiusura = 20;
input double SizeLotto = 0.1;
input int MagicNumber = 12345;
double massimo = 0;
double minimo = DBL_MAX;
bool lineaDisegnata = false;
bool pendentiPiazzati = false;
bool livelliCalcolati = false;
datetime giornoCorrente = 0;
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(MagicNumber);
   giornoCorrente = iTime(_Symbol, PERIOD_D1, 0);
   return(INIT_SUCCEEDED);
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void CalcolaLivelliStorici()
{
   MqlDateTime ora_corrente;
   TimeToStruct(TimeCurrent(), ora_corrente);
   
   if(ora_corrente.hour >= OraFine && !livelliCalcolati)
   {
      datetime oggi = iTime(_Symbol, PERIOD_D1, 0);
      
      for(int i = 0; i < 1000; i++)
      {
         datetime tempo_barra = iTime(_Symbol, PERIOD_CURRENT, i);
         MqlDateTime dt;
         TimeToStruct(tempo_barra, dt);
         
         if(tempo_barra < oggi) break;
         
         if(dt.hour >= OraInizio && dt.hour < OraFine)
         {
            double high = iHigh(_Symbol, PERIOD_CURRENT, i);
            double low = iLow(_Symbol, PERIOD_CURRENT, i);
            
            if(high > massimo) massimo = high;
            if(low < minimo) minimo = low;
         }
      }
      
      livelliCalcolati = true;
   }
}
//+------------------------------------------------------------------+
//|                                                                  |
//+------------------------------------------------------------------+
void OnTick()
{
   datetime oggi = iTime(_Symbol, PERIOD_D1, 0);
   if(oggi != giornoCorrente)
   {
      massimo = 0;
      minimo = DBL_MAX;
      lineaDisegnata = false;
      pendentiPiazzati = false;
      livelliCalcolati = false;
      giornoCorrente = oggi;
   }
   
   CalcolaLivelliStorici();
   
   MqlDateTime ora_corrente;
   TimeToStruct(TimeCurrent(), ora_corrente);
   
   string status = "\n=== STATUS BOT ===\n";
   status += "Ora attuale: " + IntegerToString(ora_corrente.hour) + ":" + IntegerToString(ora_corrente.min) + "\n";
   status += "Range orario: " + IntegerToString(OraInizio) + ":00 - " + IntegerToString(OraFine) + ":00\n";
   status += "Chiusura: " + IntegerToString(OraChiusura) + ":00\n";
   status += "---\n";
   status += "Livelli calcolati: " + (livelliCalcolati ? "SI" : "NO") + "\n";
   status += "Massimo: " + (massimo > 0 ? DoubleToString(massimo, _Digits) : "N/A") + "\n";
   status += "Minimo: " + (minimo < DBL_MAX ? DoubleToString(minimo, _Digits) : "N/A") + "\n";
   status += "Linee disegnate: " + (lineaDisegnata ? "SI" : "NO") + "\n";
   status += "Pendenti piazzati: " + (pendentiPiazzati ? "SI" : "NO") + "\n";
   
   if(ora_corrente.hour >= OraInizio && ora_corrente.hour < OraFine)
   {
      status += "---\n";
      status += "STATO: Raccolta massimi/minimi in corso\n";
   }
   else if(ora_corrente.hour >= OraFine && ora_corrente.hour < OraChiusura)
   {
      status += "---\n";
      status += "STATO: Attesa esecuzione pendenti\n";
   }
   else if(ora_corrente.hour >= OraChiusura)
   {
      status += "---\n";
      status += "STATO: Chiusura operazioni\n";
   }
   
   Comment(status);
   
   if(ora_corrente.hour >= OraInizio && ora_corrente.hour < OraFine)
   {
      double high = iHigh(_Symbol, PERIOD_CURRENT, 0);
      double low = iLow(_Symbol, PERIOD_CURRENT, 0);
      
      if(high > massimo) massimo = high;
      if(low < minimo) minimo = low;
      
      lineaDisegnata = false;
      pendentiPiazzati = false;
   }
   
   if(ora_corrente.hour >= OraFine && !lineaDisegnata)
   {
      ObjectDelete(0, "LineaMassimo");
      ObjectDelete(0, "LineaMinimo");
      ObjectDelete(0, "TestoMassimo");
      ObjectDelete(0, "TestoMinimo");
      
      ObjectCreate(0, "LineaMassimo", OBJ_HLINE, 0, 0, massimo);
      ObjectSetInteger(0, "LineaMassimo", OBJPROP_COLOR, clrBlue);
      ObjectSetInteger(0, "LineaMassimo", OBJPROP_WIDTH, 1);
      
      ObjectCreate(0, "LineaMinimo", OBJ_HLINE, 0, 0, minimo);
      ObjectSetInteger(0, "LineaMinimo", OBJPROP_COLOR, clrBlue);
      ObjectSetInteger(0, "LineaMinimo", OBJPROP_WIDTH, 1);
      
      ObjectCreate(0, "TestoMassimo", OBJ_TEXT, 0, TimeCurrent(), massimo);
      ObjectSetString(0, "TestoMassimo", OBJPROP_TEXT, " " + DoubleToString(massimo, _Digits));
      ObjectSetInteger(0, "TestoMassimo", OBJPROP_COLOR, clrBlue);
      
      ObjectCreate(0, "TestoMinimo", OBJ_TEXT, 0, TimeCurrent(), minimo);
      ObjectSetString(0, "TestoMinimo", OBJPROP_TEXT, " " + DoubleToString(minimo, _Digits));
      ObjectSetInteger(0, "TestoMinimo", OBJPROP_COLOR, clrBlue);
      
      lineaDisegnata = true;
   }
   
   if(lineaDisegnata && !pendentiPiazzati)
   {
      trade.BuyStop(SizeLotto, massimo, _Symbol, minimo, 0);
      trade.SellStop(SizeLotto, minimo, _Symbol, massimo, 0);
      pendentiPiazzati = true;
   }
   
   if(ora_corrente.hour >= OraChiusura)
   {
      for(int i = PositionsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = PositionGetTicket(i);
         if(PositionSelectByTicket(ticket))
         {
            if(PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == MagicNumber)
            {
               trade.PositionClose(ticket);
            }
         }
      }
      
      for(int i = OrdersTotal() - 1; i >= 0; i--)
      {
         ulong ticket = OrderGetTicket(i);
         if(OrderSelect(ticket))
         {
            if(OrderGetString(ORDER_SYMBOL) == _Symbol && OrderGetInteger(ORDER_MAGIC) == MagicNumber)
            {
               trade.OrderDelete(ticket);
            }
         }
      }
   }
}
//+------------------------------------------------------------------+