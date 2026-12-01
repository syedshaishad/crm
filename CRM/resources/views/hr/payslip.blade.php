@extends('layouts.app')
@section('title','Payslip '.$payroll->label())
@section('content')

<x-page-header :title="'Payslip · '.$payroll->label()" crumb="Your salary statement" icon='<path d="M6 2h9l5 5v15H6z"/><path d="M14 2v6h6"/>' :back="route('my.payslips')"/>
<div class="card form-card" style="max-width:680px">
@include('payroll.partials.slip-table', compact('payroll', 'payslip'))
</div>
@endsection
