function [y,lpState] = applyPianoFilter(x,mode,cutoff,fs,lpState)
% APPLYPIANOFILTER
% First-order low-pass and high-pass filters.
% lpState preserves filter continuity between audio blocks.

x = x(:);

% Original signal: no filtering.
if strcmpi(mode,'Original')
    y = x;
    return;
end

% Keep cutoff within a safe range.
cutoff = max(1,min(cutoff,0.45*fs));

% First-order filter coefficient.
alpha = exp(-2*pi*cutoff/fs);

low = zeros(size(x));
state = lpState;

% Low-pass filter.
for n = 1:length(x)

    state = (1-alpha)*x(n) + alpha*state;

    low(n) = state;

end

% Save state for the next audio block.
lpState = state;

% Select filter output.
if strcmpi(mode,'LPF')

    y = low;

elseif strcmpi(mode,'HPF')

    y = x-low;

else

    error('Invalid filter mode: %s',mode);

end

end