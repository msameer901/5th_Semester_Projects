function PolyphonicDigitalPiano
clc;

%% AUDIO SETTINGS
fs = 44100;
blockSize = 882;                 % 20 ms audio blocks
numberOfNotes = 25;

% Check audio output support
if exist('audioDeviceWriter','class') ~= 8 && ...
        exist('audioDeviceWriter','file') ~= 2
    errordlg(['AudioDeviceWriter is unavailable. ' ...
        'This version requires MATLAB Audio Toolbox.'], ...
        'Audio Toolbox Required');
    return;
end

%% NOTE INFORMATION
[noteNames,frequencies,~] = generateFrequencies();

computerKeys = { ...
    'z','s','x','d','c','v','g','b','h','n', ...
    'j','m','q','2','w','3','e','r','5','t', ...
    '6','y','7','u','i'};

whiteIndices = [1 3 5 6 8 10 12 13 15 17 18 20 22 24 25];
blackIndices = [2 4 7 9 11 14 16 19 21 23];

%% CREATE AUDIO WRITER
try
    writer = audioDeviceWriter('SampleRate',fs);
catch ME
    errordlg(sprintf('Could not open audio output:\n\n%s', ...
        ME.message),'Audio Device Error');
    return;
end

%% CREATE GUI
fig = figure( ...
    'Name','Polyphonic Digital Piano', ...
    'NumberTitle','off', ...
    'MenuBar','none', ...
    'Color',[0.94 0.95 0.97], ...
    'Position',[70 60 1180 760], ...
    'Resize','off', ...
    'WindowKeyPressFcn',@keyPressed, ...
    'WindowKeyReleaseFcn',@keyReleased, ...
    'CloseRequestFcn',@closeApplication);

%% APPLICATION DATA
app.fs = fs;
app.blockSize = blockSize;
app.noteNames = noteNames;
app.frequencies = frequencies;
app.computerKeys = computerKeys;

% Separate input states:
% A note remains active if either input source is active.
app.keyboardActive = false(1,numberOfNotes);
app.mouseActive = false(1,numberOfNotes);
app.active = false(1,numberOfNotes);

app.gain = zeros(1,numberOfNotes);
app.phase = zeros(1,numberOfNotes);

app.waveform = 'Sine';
app.volume = 0.50;
app.cutoff = 1000;
app.filterMode = 'Original';
app.lpState = 0;

app.plotBuffer = zeros(4096,1);
app.writer = writer;
app.timerObj = [];

app.tickCount = 0;
app.audioErrorShown = false;

%% TITLE
uicontrol(fig,'Style','text', ...
    'String','POLYPHONIC DIGITAL PIANO', ...
    'FontSize',19,'FontWeight','bold', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[25 710 1130 30]);

uicontrol(fig,'Style','text', ...
    'String','EE-232 Signals and Systems | MATLAB R2022', ...
    'FontSize',10, ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[25 687 1130 20]);

%% WAVEFORM CONTROL
uicontrol(fig,'Style','text', ...
    'String','Waveform','FontWeight','bold', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[30 645 100 22]);

app.wavePopup = uicontrol(fig,'Style','popupmenu', ...
    'String',{'Sine','Square','Sawtooth'}, ...
    'Value',1, ...
    'Position',[30 615 140 28], ...
    'Callback',@waveformChanged);

%% VOLUME CONTROL
uicontrol(fig,'Style','text', ...
    'String','Volume','FontWeight','bold', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[205 645 100 22]);

app.volumeSlider = uicontrol(fig,'Style','slider', ...
    'Min',0,'Max',1,'Value',app.volume, ...
    'Position',[205 620 180 20], ...
    'Callback',@volumeChanged);

app.volumeText = uicontrol(fig,'Style','text', ...
    'String','50%', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[390 617 55 25]);

%% FILTER CONTROL
uicontrol(fig,'Style','text', ...
    'String','Filter Mode','FontWeight','bold', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[475 645 120 22]);

app.filterPopup = uicontrol(fig,'Style','popupmenu', ...
    'String',{'Original','Low-pass (LPF)','High-pass (HPF)'}, ...
    'Value',1, ...
    'Position',[475 615 165 28], ...
    'Callback',@filterChanged);

%% CUTOFF CONTROL
uicontrol(fig,'Style','text', ...
    'String','Cutoff Frequency (Hz)','FontWeight','bold', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[675 645 160 22]);

app.cutoffSlider = uicontrol(fig,'Style','slider', ...
    'Min',100,'Max',5000,'Value',app.cutoff, ...
    'Position',[675 620 230 20], ...
    'Callback',@cutoffChanged);

app.cutoffText = uicontrol(fig,'Style','text', ...
    'String','1000 Hz', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[910 617 80 25]);

%% STATUS
app.noteStatus = uicontrol(fig,'Style','text', ...
    'String','Active notes: none', ...
    'HorizontalAlignment','left', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[30 570 550 25]);

app.filterStatus = uicontrol(fig,'Style','text', ...
    'String','Filter: Original', ...
    'FontWeight','bold', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[650 570 450 25]);

%% PIANO LABEL
uicontrol(fig,'Style','text', ...
    'String','Click piano keys to turn notes on/off | Hold computer keys to play', ...
    'FontWeight','bold', ...
    'BackgroundColor',get(fig,'Color'), ...
    'Position',[30 530 1120 25]);

%% CREATE WHITE PIANO KEYS
keyX = 35;
keyY = 355;
whiteW = 70;
whiteH = 155;

app.whiteButtons = zeros(1,length(whiteIndices));
app.blackButtons = zeros(1,length(blackIndices));

for k = 1:length(whiteIndices)

    idx = whiteIndices(k);
    x = keyX + (k-1)*whiteW;

    app.whiteButtons(k) = uicontrol(fig, ...
        'Style','pushbutton', ...
        'String',noteNames{idx}, ...
        'FontSize',10, ...
        'FontWeight','bold', ...
        'BackgroundColor',[1 1 1], ...
        'Position',[x keyY whiteW whiteH], ...
        'Callback',@(src,event)mouseKeyClicked(idx));

end

%% CREATE BLACK PIANO KEYS
for k = 1:length(blackIndices)

    idx = blackIndices(k);
    numberWhiteBefore = sum(whiteIndices < idx);
    x = keyX + numberWhiteBefore*whiteW - 18;

    app.blackButtons(k) = uicontrol(fig, ...
        'Style','pushbutton', ...
        'String',noteNames{idx}, ...
        'FontSize',8, ...
        'FontWeight','bold', ...
        'BackgroundColor',[0.12 0.14 0.18], ...
        'ForegroundColor',[1 1 1], ...
        'Position',[x keyY+65 36 90], ...
        'Callback',@(src,event)mouseKeyClicked(idx));

end

%% TIME-DOMAIN PLOT
app.axWave = axes('Parent',fig, ...
    'Units','pixels', ...
    'Position',[75 205 475 105]);

title(app.axWave,'Time-Domain Signal');
xlabel(app.axWave,'Time (seconds)');
ylabel(app.axWave,'Amplitude');
grid(app.axWave,'on');

app.waveLine = plot(app.axWave, ...
    zeros(4096,1),zeros(4096,1),'LineWidth',1);

xlim(app.axWave,[0 4096/fs]);
ylim(app.axWave,[-1 1]);

%% FREQUENCY-DOMAIN PLOT
app.axFFT = axes('Parent',fig, ...
    'Units','pixels', ...
    'Position',[665 205 450 105]);

title(app.axFFT,'Magnitude Spectrum');
xlabel(app.axFFT,'Frequency (Hz)');
ylabel(app.axFFT,'Magnitude');
grid(app.axFFT,'on');

app.fftLine = plot(app.axFFT, ...
    zeros(2049,1),zeros(2049,1),'LineWidth',1);

xlim(app.axFFT,[0 5000]);

%% INSTRUCTIONS
uicontrol(fig,'Style','text', ...
    'String',[ ...
    'Computer keys: Z S X D C V G B H N J M Q 2 W 3 E R 5 T 6 Y 7 U I' newline ...
    'Hold a computer key to play. Release it to stop that note.' newline ...
    'Key = Original | Ctrl + key = Low-pass (LPF) | Alt + key = High-pass (HPF). Cutoff set by slider.' newline ...
    'Click a piano key to toggle it on/off. Multiple notes can play together.'], ...
    'FontSize',10, ...
    'HorizontalAlignment','left', ...
    'BackgroundColor',[0.89 0.91 0.94], ...
    'Position',[30 70 1120 95]);

%% SAVE APPLICATION DATA
guidata(fig,app);

%% START CONTINUOUS AUDIO TIMER
tmr = timer( ...
    'ExecutionMode','fixedRate', ...
    'Period',blockSize/fs, ...
    'BusyMode','drop', ...
    'TimerFcn',@(~,~)audioTick(fig), ...
    'ErrorFcn',@timerError);

app = guidata(fig);
app.timerObj = tmr;
guidata(fig,app);

% Pre-fill the output queue with silence so MATLAB timer jitter
% does not cause buffer underruns (clicks/gaps).
try
    for p = 1:4
        writer(zeros(blockSize,1));
    end
catch
end

try
    start(tmr);
catch ME
    delete(tmr);
    release(writer);
    delete(fig);
    errordlg(ME.message,'Timer Error');
    return;
end

%% CALLBACKS

    function waveformChanged(src,~)

        a = guidata(fig);
        choices = get(src,'String');
        a.waveform = choices{get(src,'Value')};
        guidata(fig,a);

    end

    function volumeChanged(src,~)

        a = guidata(fig);
        a.volume = get(src,'Value');

        set(a.volumeText,'String', ...
            sprintf('%d%%',round(100*a.volume)));

        guidata(fig,a);

    end

    function filterChanged(src,~)

        a = guidata(fig);
        choices = get(src,'String');
        selected = choices{get(src,'Value')};

        if strcmp(selected,'Low-pass (LPF)')
            a.filterMode = 'LPF';
        elseif strcmp(selected,'High-pass (HPF)')
            a.filterMode = 'HPF';
        else
            a.filterMode = 'Original';
        end

        % Reset filter memory when changing filter mode.
        a.lpState = 0;

        guidata(fig,a);
        updateStatus();

    end

    function cutoffChanged(src,~)

        a = guidata(fig);
        a.cutoff = get(src,'Value');

        set(a.cutoffText,'String', ...
            sprintf('%.0f Hz',a.cutoff));

        guidata(fig,a);
        updateStatus();

    end

    function mouseKeyClicked(idx)

        a = guidata(fig);

        % Mouse state is independent of keyboard state.
        a.mouseActive(idx) = ~a.mouseActive(idx);

        a.active = a.keyboardActive | a.mouseActive;

        guidata(fig,a);
        updateStatus();
        updatePianoKeys();

    end

    function keyPressed(~,event)

        a = guidata(fig);
        key = lower(event.Key);

        idx = find(strcmp(a.computerKeys,key),1);

        if isempty(idx)
            return;
        end

        % Ignore key-repeat events for an already held note.
        if a.keyboardActive(idx)
            return;
        end

        % Modifier selects the filter applied to the combined output:
        %   key        -> Original
        %   Ctrl + key -> Low-pass
        %   Alt  + key -> High-pass
        mods = event.Modifier;
        if any(strcmp(mods,'control'))
            newMode = 'LPF';
        elseif any(strcmp(mods,'alt'))
            newMode = 'HPF';
        else
            newMode = 'Original';
        end
        a = setFilterMode(a,newMode);

        a.keyboardActive(idx) = true;
        a.active = a.keyboardActive | a.mouseActive;

        guidata(fig,a);
        updateStatus();
        updatePianoKeys();

    end

    function keyReleased(~,event)

        a = guidata(fig);
        key = lower(event.Key);

        idx = find(strcmp(a.computerKeys,key),1);

        if isempty(idx)
            return;
        end

        % Release only the computer-key input.
        a.keyboardActive(idx) = false;
        a.active = a.keyboardActive | a.mouseActive;

        guidata(fig,a);
        updateStatus();
        updatePianoKeys();

    end

    function a = setFilterMode(a,newMode)
        % Apply a filter mode and keep the Filter Mode menu in sync.

        if ~strcmp(a.filterMode,newMode)
            a.filterMode = newMode;
            a.lpState = 0;          % reset filter memory on mode change
        end

        switch newMode
            case 'LPF'
                set(a.filterPopup,'Value',2);
            case 'HPF'
                set(a.filterPopup,'Value',3);
            otherwise
                set(a.filterPopup,'Value',1);
        end

    end

    function updateStatus()

        if ~isgraphics(fig)
            return;
        end

        a = guidata(fig);
        activeIdx = find(a.active);

        if isempty(activeIdx)
            noteString = 'Active notes: none';
        else
            noteString = ['Active notes: ' ...
                strjoin(a.noteNames(activeIdx),', ')];
        end

        set(a.noteStatus,'String',noteString);

        set(a.filterStatus,'String', ...
            ['Filter: ' a.filterMode ...
            ' | Cutoff: ' num2str(round(a.cutoff)) ' Hz']);

    end

    function updatePianoKeys()

        if ~isgraphics(fig)
            return;
        end

        a = guidata(fig);

        for ii = 1:length(whiteIndices)

            idx = whiteIndices(ii);

            if a.active(idx)
                keyColor = [0.55 0.82 0.62];
            else
                keyColor = [1 1 1];
            end

            set(a.whiteButtons(ii),'BackgroundColor',keyColor);

        end

        for ii = 1:length(blackIndices)

            idx = blackIndices(ii);

            if a.active(idx)
                keyColor = [0.25 0.65 0.40];
            else
                keyColor = [0.12 0.14 0.18];
            end

            set(a.blackButtons(ii),'BackgroundColor',keyColor);

        end

    end

    function timerError(~,event)

        try
            disp('Digital piano timer error:');
            disp(event.Data);
        catch
            warning('The digital piano audio timer encountered an error.');
        end

    end

    function closeApplication(~,~)

        if ~isgraphics(fig)
            return;
        end

        a = guidata(fig);

        % Stop and delete timer first.
        try
            if ~isempty(a.timerObj) && isvalid(a.timerObj)
                stop(a.timerObj);
                delete(a.timerObj);
            end
        catch
        end

        % Release audio hardware.
        try
            release(a.writer);
        catch
        end

        delete(fig);

    end

end