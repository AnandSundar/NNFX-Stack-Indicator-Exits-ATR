#property strict
#property indicator_chart_window
#property indicator_plots 6
#property indicator_buffers 10

#property indicator_label1  "Baseline"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrDeepSkyBlue
#property indicator_width1  2

#property indicator_label2  "ExitSuperTrend"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrOrange
#property indicator_width2  1

#property indicator_label3  "BuySignal"
#property indicator_type3   DRAW_ARROW
#property indicator_color3  clrLime
#property indicator_width3  2

#property indicator_label4  "SellSignal"
#property indicator_type4   DRAW_ARROW
#property indicator_color4  clrTomato
#property indicator_width4  2

#property indicator_label5  "ExitLong"
#property indicator_type5   DRAW_ARROW
#property indicator_color5  clrAqua
#property indicator_width5  2

#property indicator_label6  "ExitShort"
#property indicator_type6   DRAW_ARROW
#property indicator_color6  clrMagenta
#property indicator_width6  2

input string Baseline_Path = "Coral";
input int    Coral_Period = 34;
input double Coral_Coefficient = 0.4;

input string C1_Path = "QQE";
input int    QQE_RSI_Period = 14;
input int    QQE_SF = 5;
input double QQE_Factor = 4.236;

input string C2_Path = "Advanced ADX";
input int    ADX_Period = 14;
input double ADX_Minimum = 20.0;

input string Volume_Path = "waddah_attar_explosion";
input int    WAE_Sensitivity = 150;
input int    WAE_FastEMA = 20;
input int    WAE_SlowEMA = 40;
input int    WAE_BBPeriod = 20;
input double WAE_BBDeviation = 2.0;
input int    WAE_DeadZonePip = 30;

input string Exit_Path = "supertrend";
input int    ST_ATR_Period = 10;
input double ST_Multiplier = 3.0;

input int    ATR_Period = 14;
input bool   ShowATRTopLeft = true;

input bool   RequireBaseline = true;
input bool   RequireC2 = true;
input bool   RequireVolume = true;
input bool   ShowDebugComment = true;
input int    EntryArrowOffsetPoints = 100;
input int    ExitArrowOffsetPoints = 140;

int hBaseline = INVALID_HANDLE;
int hC1 = INVALID_HANDLE;
int hC2 = INVALID_HANDLE;
int hVol = INVALID_HANDLE;
int hExit = INVALID_HANDLE;
int hATR = INVALID_HANDLE;

double BaselineBuffer[];
double ExitBuffer[];
double BuyArrowBuffer[];
double SellArrowBuffer[];
double ExitLongArrowBuffer[];
double ExitShortArrowBuffer[];
double SignalStateBuffer[];
double QQEFastBuffer[];
double QQESlowBuffer[];
double ADXMainBuffer[];

bool CopySeriesBuffer(const int handle,const int buffer,const int count,double &arr[])
{
   ArrayResize(arr,count);
   ArraySetAsSeries(arr,true);
   return (CopyBuffer(handle,buffer,0,count,arr) == count);
}

int OnInit()
{
   SetIndexBuffer(0,BaselineBuffer,INDICATOR_DATA);
   SetIndexBuffer(1,ExitBuffer,INDICATOR_DATA);
   SetIndexBuffer(2,BuyArrowBuffer,INDICATOR_DATA);
   SetIndexBuffer(3,SellArrowBuffer,INDICATOR_DATA);
   SetIndexBuffer(4,ExitLongArrowBuffer,INDICATOR_DATA);
   SetIndexBuffer(5,ExitShortArrowBuffer,INDICATOR_DATA);
   SetIndexBuffer(6,SignalStateBuffer,INDICATOR_CALCULATIONS);
   SetIndexBuffer(7,QQEFastBuffer,INDICATOR_CALCULATIONS);
   SetIndexBuffer(8,QQESlowBuffer,INDICATOR_CALCULATIONS);
   SetIndexBuffer(9,ADXMainBuffer,INDICATOR_CALCULATIONS);

   ArraySetAsSeries(BaselineBuffer,true);
   ArraySetAsSeries(ExitBuffer,true);
   ArraySetAsSeries(BuyArrowBuffer,true);
   ArraySetAsSeries(SellArrowBuffer,true);
   ArraySetAsSeries(ExitLongArrowBuffer,true);
   ArraySetAsSeries(ExitShortArrowBuffer,true);
   ArraySetAsSeries(SignalStateBuffer,true);
   ArraySetAsSeries(QQEFastBuffer,true);
   ArraySetAsSeries(QQESlowBuffer,true);
   ArraySetAsSeries(ADXMainBuffer,true);

   PlotIndexSetInteger(2,PLOT_ARROW,233);
   PlotIndexSetInteger(3,PLOT_ARROW,234);
   PlotIndexSetInteger(4,PLOT_ARROW,251);
   PlotIndexSetInteger(5,PLOT_ARROW,252);

   for(int p=0; p<6; p++)
      PlotIndexSetDouble(p,PLOT_EMPTY_VALUE,EMPTY_VALUE);

   IndicatorSetString(INDICATOR_SHORTNAME,"NNFX Stack Indicator + Exits + ATR");

   hBaseline = iCustom(_Symbol,_Period,Baseline_Path,Coral_Period,Coral_Coefficient);
   hC1 = iCustom(_Symbol,_Period,C1_Path,QQE_RSI_Period,QQE_SF,QQE_Factor);
   hC2 = iCustom(_Symbol,_Period,C2_Path,ADX_Period);
   hVol = iCustom(_Symbol,_Period,Volume_Path,WAE_Sensitivity,WAE_FastEMA,WAE_SlowEMA,WAE_BBPeriod,WAE_BBDeviation,WAE_DeadZonePip);
   hExit = iCustom(_Symbol,_Period,Exit_Path,ST_ATR_Period,ST_Multiplier);
   hATR = iATR(_Symbol,_Period,ATR_Period);

   if(hBaseline==INVALID_HANDLE || hC1==INVALID_HANDLE || hC2==INVALID_HANDLE || hVol==INVALID_HANDLE || hExit==INVALID_HANDLE || hATR==INVALID_HANDLE)
   {
      Print("NNFX Stack Indicator: failed to create one or more indicator handles.");
      return(INIT_FAILED);
   }

   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   if(hBaseline!=INVALID_HANDLE) IndicatorRelease(hBaseline);
   if(hC1!=INVALID_HANDLE) IndicatorRelease(hC1);
   if(hC2!=INVALID_HANDLE) IndicatorRelease(hC2);
   if(hVol!=INVALID_HANDLE) IndicatorRelease(hVol);
   if(hExit!=INVALID_HANDLE) IndicatorRelease(hExit);
   if(hATR!=INVALID_HANDLE) IndicatorRelease(hATR);
   Comment("");
}

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < 20)
      return 0;

   ArraySetAsSeries(open,true);
   ArraySetAsSeries(high,true);
   ArraySetAsSeries(low,true);
   ArraySetAsSeries(close,true);

   double baselineVals[];
   double exitVals[];
   double qqe0[];
   double qqe1[];
   double adxMain[];
   double plusDI[];
   double minusDI[];
   double waeUp[];
   double waeDn[];
   double waeExplosion[];
   double waeDead[];
   double atrVals[];

   int need = MathMin(rates_total,1500);
   if(!CopySeriesBuffer(hBaseline,0,need,baselineVals)) return prev_calculated;
   if(!CopySeriesBuffer(hExit,0,need,exitVals)) return prev_calculated;
   if(!CopySeriesBuffer(hC1,0,need,qqe0)) return prev_calculated;
   if(!CopySeriesBuffer(hC1,1,need,qqe1)) return prev_calculated;
   if(!CopySeriesBuffer(hC2,0,need,adxMain)) return prev_calculated;
   if(!CopySeriesBuffer(hC2,1,need,plusDI)) return prev_calculated;
   if(!CopySeriesBuffer(hC2,2,need,minusDI)) return prev_calculated;
   if(!CopySeriesBuffer(hVol,0,need,waeUp)) return prev_calculated;
   if(!CopySeriesBuffer(hVol,1,need,waeDn)) return prev_calculated;
   if(!CopySeriesBuffer(hVol,2,need,waeExplosion)) return prev_calculated;
   if(!CopySeriesBuffer(hVol,3,need,waeDead)) return prev_calculated;
   if(!CopySeriesBuffer(hATR,0,3,atrVals)) return prev_calculated;

   int start = (prev_calculated == 0) ? need - 3 : MathMin(need - 3, rates_total - prev_calculated + 2);
   double entryOffset = EntryArrowOffsetPoints * _Point;
   double exitOffset  = ExitArrowOffsetPoints  * _Point;

   for(int i=start; i>=0; i--)
   {
      BaselineBuffer[i] = baselineVals[i];
      ExitBuffer[i] = exitVals[i];
      BuyArrowBuffer[i] = EMPTY_VALUE;
      SellArrowBuffer[i] = EMPTY_VALUE;
      ExitLongArrowBuffer[i] = EMPTY_VALUE;
      ExitShortArrowBuffer[i] = EMPTY_VALUE;
      SignalStateBuffer[i] = 0;
      QQEFastBuffer[i] = qqe0[i];
      QQESlowBuffer[i] = qqe1[i];
      ADXMainBuffer[i] = adxMain[i];

      bool baselineBull = close[i] > baselineVals[i];
      bool baselineBear = close[i] < baselineVals[i];

      bool qqeBullCross = (qqe0[i+1] <= qqe1[i+1] && qqe0[i] > qqe1[i]);
      bool qqeBearCross = (qqe0[i+1] >= qqe1[i+1] && qqe0[i] < qqe1[i]);

      bool c2Bull = (adxMain[i] >= ADX_Minimum && plusDI[i] > minusDI[i]);
      bool c2Bear = (adxMain[i] >= ADX_Minimum && minusDI[i] > plusDI[i]);

      bool volBull = (waeUp[i] > waeDn[i] && waeExplosion[i] > waeDead[i]);
      bool volBear = (waeDn[i] > waeUp[i] && waeExplosion[i] > waeDead[i]);

      bool buyOk = qqeBullCross;
      bool sellOk = qqeBearCross;

      if(RequireBaseline)
      {
         buyOk = buyOk && baselineBull;
         sellOk = sellOk && baselineBear;
      }
      if(RequireC2)
      {
         buyOk = buyOk && c2Bull;
         sellOk = sellOk && c2Bear;
      }
      if(RequireVolume)
      {
         buyOk = buyOk && volBull;
         sellOk = sellOk && volBear;
      }

      if(buyOk)
      {
         BuyArrowBuffer[i] = low[i] - entryOffset;
         SignalStateBuffer[i] = 1;
      }
      else if(sellOk)
      {
         SellArrowBuffer[i] = high[i] + entryOffset;
         SignalStateBuffer[i] = -1;
      }

      bool exitLong = (close[i+1] >= exitVals[i+1] && close[i] < exitVals[i]);
      bool exitShort = (close[i+1] <= exitVals[i+1] && close[i] > exitVals[i]);

      if(exitLong)
         ExitLongArrowBuffer[i] = high[i] + exitOffset;
      if(exitShort)
         ExitShortArrowBuffer[i] = low[i] - exitOffset;
   }

   string txt = "NNFX Stack | Baseline=" + Baseline_Path + " | C1=" + C1_Path + " | C2=" + C2_Path + " | Vol=" + Volume_Path + " | Exit=" + Exit_Path;
   if(ShowATRTopLeft)
      txt += "\nATR(" + IntegerToString(ATR_Period) + ") = " + DoubleToString(atrVals[0],_Digits);
   if(ShowDebugComment)
      txt += "\nArrows: Buy/Sell + ExitLong/ExitShort | Buffers: Coral[0], QQE[0/1], ADX[0/1/2], WAE[0/1/2/3], ST[0]";
   Comment(txt);

   return rates_total;
}