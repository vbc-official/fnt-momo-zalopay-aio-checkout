<#
.SYNOPSIS
PowerShell runner for standalone skill repository fnt-momo-zalopay-aio-checkout.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/fnt-momo-zalopay-aio-checkout'
)

$ErrorActionPreference = 'Stop'
$SkillId = '404'
$SkillSlug = 'fnt-momo-zalopay-aio-checkout'
$RepoUrl = 'https://github.com/vbc-official/fnt-momo-zalopay-aio-checkout.git'

$RequiredInputs = @(
    @{ Field = 'Thông tin đối tác MoMo'; Detail = 'partnerCode, accessKey, secretKey (cho UAT và Production), redirectUrl và ipnUrl.' },
    @{ Field = 'Thông tin đối tác ZaloPay'; Detail = 'app_id, key1 (ký request tạo đơn), key2 (xác minh callback) và callback_url.' },
    @{ Field = 'Thông tin đơn hàng & thiết bị'; Detail = 'orderId/app_trans_id duy nhất, số tiền VND, mô tả đơn, nền tảng gọi (web desktop, mobile web hay native app).' },
    @{ Field = 'Cấu hình thời gian hết hạn'; Detail = 'expire_duration_seconds (thường 900 giây = 15 phút) để tự động hủy phiên giao dịch treo.' }
)
$Checklist = @(
    'PaymentService với MoMoAdapter và ZaloPayAdapter hỗ trợ đầy đủ create, callback, query, refund.',
    'Bảng lưu payment_attempts lưu vết requestId, app_trans_id, raw callback và mã lỗi từng ví.',
    'Cấu hình xử lý redirect về ứng dụng (Universal Links / App Links) sau khi thanh toán xong trên mobile.',
    'Bộ test sandbox xác nhận đủ luồng thành công, hủy, hết hạn và hoàn tiền.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Tích hợp thanh toán ví điện tử MoMo và ZaloPay cho Web/App'
            Category = 'Tích hợp Web/App & Fintech Việt Nam'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
